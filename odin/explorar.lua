-- EXPLORADOR DE HUNTS: entra em cada portal da sala de hunts, anota para onde vai, o que tem la
-- e quem esta cacando, e volta. As ordens chegam por arquivo (remoto/ordem.json), so dentro desta pasta.
local DIR = configDir .. "/remoto"
if not g_resources.directoryExists(DIR) then g_resources.makeDir(DIR) end
if type(cfg.expl) ~= "table" then cfg.expl = { ativo = false } end
local E = cfg.expl

local linhas = {}
if g_resources.fileExists(OdinPasta .. "/log.txt") then
  for l in g_resources.readFileContents(OdinPasta .. "/log.txt"):gmatch("[^\n]+") do table.insert(linhas, l) end
end
local function log(text)
  table.insert(linhas, os.date("%H:%M:%S") .. "  " .. text)
  while #linhas > 400 do table.remove(linhas, 1) end
  g_resources.writeFileContents(OdinPasta .. "/log.txt", table.concat(linhas, "\n") .. "\n")
end
Pala.logRemoto = log
local function gravar(nome, tabela)
  local ok, s = pcall(json.encode, tabela)
  g_resources.writeFileContents(DIR .. "/" .. nome, ok and s or tostring(s))
end
local function chave(p) return p.x .. "," .. p.y .. "," .. p.z end
local function dist(a, b) return a.z == b.z and math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) or 999 end

-- textos do servidor e do chao perto do char
local textos = {}
local function ouvir(t) if t and #t > 0 then table.insert(textos, t) if #textos > 30 then table.remove(textos, 1) end end end
onTextMessage(function(_, t)
  if t:find("hitpoints") or t:find("experience") or t:find("^Loot") or t:find("sell loots") or t:find("^Using") then return end
  ouvir(t)
end)
onStaticText(function(thing, t)
  local ok, p = pcall(function() return thing:getPosition() end)
  ouvir("[chao " .. (ok and p and chave(p) or "?") .. "] " .. tostring(t))
end)

local function coisas(p)
  local tile = g_map.getTile(p)
  local l = {}
  if tile then
    for _, t in ipairs(tile:getThings()) do if not t:isCreature() then table.insert(l, t:getId()) end end
  end
  return l
end
local function criaturas()
  local mobs, players = {}, {}
  for _, c in ipairs(getSpectators(false)) do
    if c:isMonster() then mobs[c:getName()] = (mobs[c:getName()] or 0) + 1
    elseif c:isPlayer() and not c:isLocalPlayer() then table.insert(players, c:getName()) end
  end
  return mobs, players
end
local function portalCor(p)
  local cor = g_map.getMinimapColor(p)
  return cor == 215 or cor == 129 and not g_map.isPathable(p)
end
local function portaisPerto(raio)
  local p, l = pos(), {}
  for x = -raio, raio do
    for y = -raio, raio do
      local q = { x = p.x + x, y = p.y + y, z = p.z }
      local ok, sim = pcall(portalCor, q)
      if ok and sim then table.insert(l, { x = q.x, y = q.y, z = q.z, ids = coisas(q) }) end
    end
  end
  table.sort(l, function(a, b) return dist(p, a) < dist(p, b) end)
  return l
end

function Pala.explorando() return E.ativo end

-- ---------------------------------------------------------------- andar na sala
local CX, CY = 2088, 1836
local function naSala(p) return p.z == 6 and p.x >= 2026 and p.x <= 2138 and p.y >= 1794 and p.y <= 1884 end
local function reta(dx, dy, n)
  local dir = dx > 0 and 1 or dx < 0 and 3 or dy > 0 and 2 or 0
  local l = {}
  for i = 1, math.min(n, 40) do l[i] = dir end
  g_game.autoWalk(l, { x = 0, y = 0, z = 0 })
end
local ultimaOrdem, ultimaPos, mexeu = 0, nil, 0
local function rumo(alvo) -- anda sempre pelo meio dos corredores, para nao cair no portal errado
  local p = pos()
  if not ultimaPos or ultimaPos.x ~= p.x or ultimaPos.y ~= p.y then ultimaPos, mexeu = p, now end
  if now - ultimaOrdem < 400 or now - mexeu < 350 then return end
  ultimaOrdem = now
  local ns = math.abs(alvo.y - CY) > 2 and math.abs(alvo.x - CX) <= 3
  local function x(ate) reta(ate - p.x, 0, math.abs(ate - p.x)) end
  local function y(ate) reta(0, ate - p.y, math.abs(ate - p.y)) end
  if ns then
    if p.y == alvo.y then return x(alvo.x) end
    if p.x == CX then return y(alvo.y) end
    if math.abs(p.y - CY) > 2 or p.y == CY then return x(CX) end
    return y(CY)
  end
  if p.x == alvo.x then return y(alvo.y) end
  if p.y == CY then return x(alvo.x) end
  if math.abs(p.y - CY) > 2 and p.x ~= CX then return x(CX) end
  return y(CY)
end

-- ---------------------------------------------------------------- maquina de estados
local fase, desde, tentou, landing = "inicio", now, 0, nil
local function ir(f) fase, desde, tentou, mexeu = f, now, 0, now end
local function atual() return E.lista and E.lista[E.i or 1] end
local function proximo()
  E.i, E.vez = (E.i or 1) + 1, 0
  gravar("hunts.json", E.dados)
  gravar("vitrine.json", E.vitrine or {})
  saveConfig()
  ir("volta")
end

function Pala.explorarParar(motivo)
  E.ativo = false
  gravar("hunts.json", E.dados)
  log("FIM: " .. motivo)
  Pala.aviso("Exploracao: " .. motivo)
  saveConfig()
end

local function comecar(lista)
  cfg.afkVoltar = false
  E.lista, E.i, E.ativo, E.vez = lista, 1, true, 0
  E.dados = E.dados or {}
  CaveBot.setOff()
  ir("volta")
  log("INICIO: " .. #lista .. " portais")
  Pala.aviso("Explorando " .. #lista .. " hunts. O char volta a cacar no fim.")
end

local fala = 0
macro(100, function()
  if not E.ativo or not player or hppercent() <= 0 or now - desde < 0 then return end
  local p, alvo = pos(), atual()
  if not alvo then
    if not isInPz() and not naSala(p) then
      if not isInFight() and now - fala > 5000 then fala = now say("!templo") end
      return
    end
    return Pala.explorarParar("todos os portais visitados")
  end
  if fase == "inicio" then ir("volta") end
  if CaveBot.isOn() then CaveBot.setOff() end

  if fase == "volta" then
    if naSala(p) then return ir("sala") end
    if p.z == 7 and dist(p, { x = 2047, y = 2050, z = 7 }) <= 40 and isInPz() then return ir("templo") end
    Pala.segurarVenda(8000)
    if not isInFight() and now - fala > 4500 then fala = now say("!templo") end
    if TargetBot.isOff() and now - desde > 1500 then TargetBot.setOn() end

  elseif fase == "templo" then
    if naSala(p) then return ir("sala") end
    if E.bless ~= os.date("%d%H") or E.morreu then
      E.bless, E.morreu = os.date("%d%H"), nil
      desde = now
    end
    if now - desde < 1500 or player:isWalking() or not Pala.blessOk() then return end
    if hppercent() < 90 then return end
    if p.z == 7 and dist(p, { x = 2046, y = 2047, z = 7 }) == 0 then
      if now - ultimaOrdem > 700 then ultimaOrdem = now reta(-1, 0, 2) end
    elseif now - ultimaOrdem > 600 then
      ultimaOrdem = now
      autoWalk({ x = 2046, y = 2047, z = 7 }, 60, { ignoreNonPathable = true, precision = 0, ignoreCreatures = true, allowUnseen = true })
    end
    if now - desde > 60000 then log("preso no templo em " .. chave(p)) ir("volta") end

  elseif fase == "sala" then
    if not naSala(p) then -- entrou
      landing = p
      E.dados[chave(alvo)] = { x = alvo.x, y = alvo.y, z = alvo.z, dest = p, textos = textos, ids = alvo.ids, olhar = alvo.olhar, hora = os.time(), lvl = lvl() }
      textos = {}
      return ir("olhar")
    end
    if TargetBot.isOn() then TargetBot.setOff() end
    E.vitrine = E.vitrine or {}
    for _, c in ipairs(getSpectators(false)) do -- monstros em exposicao nas vitrines
      if not c:isPlayer() then local q = c:getPosition() E.vitrine[chave(q)] = c:getName() end
    end
    local perto = dist(p, alvo) <= 1
    if perto and not alvo.olhado then
      alvo.olhado = now
      alvo.ids = coisas(alvo)
      textos = {}
      local tile = g_map.getTile({ x = alvo.x, y = alvo.y, z = alvo.z })
      if tile and tile:getTopLookThing() then g_game.look(tile:getTopLookThing()) end
    end
    if perto and now - alvo.olhado < 500 then return end
    rumo(alvo)
    if perto then tentou = tentou + 1 else tentou = 0 end
    if tentou > 60 or now - desde > 60000 then
      E.dados[chave(alvo)] = { x = alvo.x, y = alvo.y, z = alvo.z, bloqueado = true, textos = textos, ids = alvo.ids }
      log("portal " .. chave(alvo) .. " nao abriu: " .. table.concat(textos, " | "))
      textos = {}
      return proximo()
    end

  elseif fase == "olhar" then
    local d = E.dados[chave(alvo)]
    local mobs, players = criaturas()
    d.mobs = d.mobs or {}
    for n, q in pairs(mobs) do d.mobs[n] = math.max(d.mobs[n] or 0, q) end
    d.players = d.players or {}
    for _, n in ipairs(players) do if not table.contains(d.players, n) then table.insert(d.players, n) end end
    if now - desde > (hppercent() < 60 and 300 or 1800) then
      d.saidas = portaisPerto(5)
      d.pz = isInPz()
      d.hp = hppercent()
      for _, t in ipairs(textos) do table.insert(d.textos, t) end
      local l = {}
      for n, q in pairs(d.mobs) do table.insert(l, n .. " x" .. q) end
      log(chave(alvo) .. " -> " .. chave(d.dest) .. (d.pz and " PZ" or "") .. " hp" .. d.hp .. " | " .. table.concat(l, ", ") .. " | players: " .. table.concat(d.players, ", ") .. " | saidas " .. #d.saidas)
      ir("sair")
    end

  elseif fase == "sair" then
    local d = E.dados[chave(alvo)]
    if dist(p, landing) > 15 then
      d.volta = p
      return proximo()
    end
    local s = d.saidas and d.saidas[1]
    if not s or now - desde > 5000 then
      return proximo() -- !templo resolve
    end
    if now - ultimaOrdem > 500 then
      ultimaOrdem = now
      autoWalk({ x = s.x, y = s.y, z = s.z }, 12, { ignoreNonPathable = true, precision = 0, ignoreCreatures = false })
    end
  end
end)

-- morreu explorando: anota e volta sozinho
local morto
macro(500, function()
  if not E.ativo then return end
  local janela = modules.game_playerdeath.deathWindow
  if hppercent() > 0 and not janela then morto = nil return end
  if not morto then
    morto = now
    E.morreu = true
    E.mortes = (E.mortes or 0) + 1
    E.vez = (E.vez or 0) + 1
    log("MORRI em " .. chave(pos()) .. " (" .. E.mortes .. ")")
    if atual() and E.dados[chave(atual())] then E.dados[chave(atual())].matou = true end
    if fase ~= "sala" and fase ~= "templo" then E.i = (E.i or 1) + 1 end
    gravar("hunts.json", E.dados)
    if E.mortes >= (E.maxMortes or 6) then E.ativo = false log("FIM: mortes demais") end
    saveConfig()
  elseif janela and now - morto > 3000 then
    morto = now + 10000
    janela.onEnter()
  end
end)

-- ---------------------------------------------------------------- ordens por arquivo
local function estado()
  local p = pos()
  local mobs, players = criaturas()
  gravar("estado.json", {
    hora = os.date("%H:%M:%S"), pos = p, hp = hppercent(), mp = manapercent(), lvl = lvl(), pz = isInPz(), luta = isInFight(),
    cave = CaveBot.isOn(), alvo = TargetBot.isOn(), expl = { ativo = E.ativo, i = E.i, fase = fase, mortes = E.mortes, total = E.lista and #E.lista }, mobs = mobs, players = players,
    portais = portaisPerto(7), textos = textos,
  })
end
Pala.estadoRemoto = estado
-- carrega de novo sem perigo: so em PZ ou fora de luta. sair = pode largar a hunt para isso e voltar para a mesma
-- a nave esta em PvP, indo ajudar ou cacando player: carregar agora deixa o char uns segundos sem reagir, e a chegada da hunt e PZ, ou seja,
-- ele carregava bem na hora em que a briga comecava. Espera acabar; se for uma caca que nao acaba, no maximo 20 min
local function naveOcupada()
  if Pala.pvpAtivo() or Pala.revidando() or cfg.caca ~= nil or Pala.bossSala() then return true end
  local L = Pala.naveMC() and Pala.naveLider()
  if L and (L.pvp or L.soc or type(L.caca) == "table") then return true end
  for _, s in ipairs(Pala.naveEstados()) do if s.pvp then return true end end
  return false
end
-- para mapear lugar novo: entra num portal, anota onde caiu e o que ha em volta. Fora de PZ ou apanhando, volta ao templo na hora
local function anotarLugar(arq, extra)
  local p, itens = pos(), {}
  for x = -9, 9 do for y = -7, 7 do
    local q = { x = p.x + x, y = p.y + y, z = p.z }
    local tile = g_map.getTile(q)
    if tile then for _, t in ipairs(tile:getItems()) do table.insert(itens, t:getId() .. "@" .. chave(q)) end end
  end end
  local bichos = {}
  for _, c in ipairs(getSpectators(false)) do
    if not c:isLocalPlayer() then table.insert(bichos, (c:isPlayer() and "P " or c:isNpc() and "N " or "M ") .. c:getName() .. "@" .. chave(c:getPosition()) .. " " .. c:getHealthPercent()) end
  end
  local d = { pos = p, pz = isInPz(), hp = hppercent(), lvl = lvl(), hora = os.date("%H:%M:%S"), itens = itens, bichos = bichos, textos = textos, portais = portaisPerto(9) }
  d.mapa = {} -- desenho do que ja foi visto: cor do minimapa e se da para pisar
  for y = -45, 45 do
    local l = {}
    for x = -60, 60 do local q = { x = p.x + x, y = p.y + y, z = p.z } local cor = g_map.getMinimapColor(q) l[#l + 1] = cor == 0 and "??" or string.format("%02x", cor) end
    d.mapa[#d.mapa + 1] = table.concat(l)
  end
  for k, v in pairs(extra or {}) do d[k] = v end
  gravar(arq, d)
  return d
end
-- fica dentro da sala do boss e anota tudo, segundo a segundo
local diario
onTextMessage(function(_, t) if diario then table.insert(diario, os.date("%H:%M:%S") .. " T " .. t:gsub("\n", " ")) end end)
onTalk(function(n, l, m, t) if diario then table.insert(diario, os.date("%H:%M:%S") .. " F" .. tostring(m) .. " " .. tostring(n) .. ": " .. tostring(t)) end end)
local function vigiarLuta(seg)
  local fim = now + seg * 1000
  local function linha(t) table.insert(diario, os.date("%H:%M:%S") .. " " .. t) end
  local n = 0
  local function ver()
    if not diario then return end
    n = n + 1
    local l = {}
    for _, c in ipairs(getSpectators(true)) do
      if not c:isLocalPlayer() then local q = c:getPosition() table.insert(l, (c:isPlayer() and "P " or c:isNpc() and "N " or "M ") .. c:getName() .. " " .. c:getHealthPercent() .. "% " .. chave(q)) end
    end
    local alvo = g_game.getAttackingCreature()
    linha(chave(pos()) .. (isInPz() and " PZ" or "") .. " hp" .. hppercent() .. "/" .. player:getMaxHealth() .. " mp" .. manapercent() .. " alvo " .. (alvo and alvo:getName() or "-") .. " tb" .. tostring(TargetBot.isOn()) .. " | " .. table.concat(l, "; "))
    if n % 5 == 0 then g_resources.writeFileContents(DIR .. "/luta.txt", table.concat(diario, "\n") .. "\n") end
    if now > fim or hppercent() <= 0 or isInPz() and n > 5 then
      linha(hppercent() <= 0 and "MORRI" or "FIM")
      g_resources.writeFileContents(DIR .. "/luta.txt", table.concat(diario, "\n") .. "\n")
      diario = nil
      anotarLugar("depois.json")
      return
    end
    schedule(1000, ver)
  end
  ver()
end
local function abrirCorpo() -- abre os corpos em volta e guarda tudo na backpack
  local p, n = pos(), 0
  diario = diario or {}
  for x = -3, 3 do for y = -3, 3 do
    local tile = g_map.getTile({ x = p.x + x, y = p.y + y, z = p.z })
    local t = tile and tile:getTopUseThing()
    if t and t:isItem() and t:isContainer() and not t:isPickupable() then
      n = n + 1
      schedule(n * 1500 - 1400, function() table.insert(diario, "abrindo " .. t:getId() .. "@" .. chave(tile:getPosition())) g_game.open(t, nil) end)
    end
  end end
  for i = 1, 14 do schedule(800 + i * 500, function()
    for _, c in pairs(getContainers()) do
      local item = c:getContainerItem()
      if item and not item:isPickupable() then
        local l = {}
        for _, it in ipairs(c:getItems()) do table.insert(l, it:getId() .. "x" .. it:getCount()) end
        if #l > 0 then
          table.insert(diario, "corpo " .. c:getName() .. ": " .. table.concat(l, ", "))
          for _, b in pairs(getContainers()) do
            local bi = b:getContainerItem()
            if bi and bi:isPickupable() and b:getItemsCount() < b:getCapacity() then g_game.move(c:getItems()[1], b:getSlotPosition(b:getItemsCount()), c:getItems()[1]:getCount()) break end
          end
        end
      end
    end
  end) end
  schedule(8500, function() table.insert(diario, "corpos: " .. n) g_resources.writeFileContents(DIR .. "/luta.txt", table.concat(diario, "\n") .. "\n") anotarLugar("depois.json") diario = nil end)
end
local function provar(o)
  CaveBot.setOff()
  textos = {}
  local ini, fim, ult = pos(), now + 25000, 0
  if o.fica then diario = {} end
  local alvo, de = { x = o.x, y = o.y, z = o.z }, { x = o.dx, y = o.dy, z = o.z }
  local function passo()
    local p = pos()
    if hppercent() <= 0 then return log("provar: morri") end
    if p.z ~= o.z or math.abs(p.x - o.x) > 40 or math.abs(p.y - o.y) > 25 then -- entrou
      log("provar " .. chave(alvo) .. " -> " .. chave(p) .. (isInPz() and " PZ" or " SEM PZ"))
      if o.fica then TargetBot.setOn() vigiarLuta(o.fica) end
      local n = 0
      local function ver()
        n = n + 1
        local d = anotarLugar("provar.json", { portal = alvo })
        if not o.fica and (not d.pz or d.hp < 70) then Pala.irTemplo() end
        if n < 4 then schedule(700, ver) end
      end
      return ver()
    end
    if now > fim then anotarLugar("provar.json", { portal = alvo, falhou = true }) diario = nil return log("provar: nao entrei em " .. chave(alvo) .. ": " .. table.concat(textos, " | ")) end
    if now - ult > 700 and not player:isWalking() then
      ult = now
      if chave(p) == chave(de) then g_game.walk(o.dir) else autoWalk(de, 60, { ignoreNonPathable = true, precision = 0, ignoreCreatures = true, allowUnseen = true }) end
    end
    schedule(100, passo)
  end
  passo()
end
function Pala.recarregarSeguro(sair)
  local pediu, saiu = now, false
  local function esperar()
    local t = g_game.getAttackingCreature()
    local treino = t and t:getName():lower():find("training") -- no treino nao ha perigo
    -- no meio de uma viagem so recarrega em PZ, e guarda a viagem para continuar depois
    local viagem = Pala.viagem()
    if now - pediu < 1200000 and naveOcupada() then return schedule(1000, esperar) end
    if isInPz() or treino or (not viagem and not isInFight() and hppercent() > 80) then
      cfg.retomar = viagem and { t = os.time(), depois = viagem } or nil
      saveConfig()
      return reload()
    end
    if (sair or Pala.recarregarSaindo) and not saiu and now - pediu > 4000 and not viagem and CaveBot.isOn() and not Pala.naveMC() and not Pala.revidando() then -- sai da hunt so para carregar e volta para a mesma
      saiu = true
      Pala.voltarTemplo("carregar a versao nova", "cave")
    end
    schedule(500, esperar)
  end
  Pala.recarregando = true
  return schedule(200, esperar)
end
macro(1000, function()
  local arq = DIR .. "/ordem.json"
  if not g_resources.fileExists(arq) then return end
  local ok, o = pcall(function() return json.decode(g_resources.readFileContents(arq)) end)
  if not ok or type(o) ~= "table" or o.id == cfg.remotoId then return end
  cfg.remotoId = o.id
  if o.char and o.char ~= player:getName() then return end -- ordem para outro char
  saveConfig()
  log("ordem " .. tostring(o.id) .. ": " .. tostring(o.acao))
  if o.acao == "reload" and Pala.recarregando then Pala.recarregarSaindo = o.sair or Pala.recarregarSaindo return -- ja tem um esperando a hora certa
  elseif o.acao == "reload" then -- nunca no meio da luta: a cura para por um instante
    return Pala.recarregarSeguro(o.sair)
  elseif o.acao == "estado" then estado() elseif o.acao == "raiox" and Pala.raioX then Pala.raioX(o.n)
  elseif o.acao == "explorar" then
    if o.zerar then E.dados, E.mortes = {}, 0 end
    E.maxMortes = o.maxMortes
    comecar(o.lista)
  elseif o.acao == "missao" and Pala.diariaLer then Pala.diariaLer(tostring(o.texto)) -- a linha da missao diaria, copiada do chat
  elseif o.acao == "perguntar" and tostring(o.texto):find("^!%l[%l ]*$") then -- um comando do servidor, e o que ele responde em 6 s
    local ate = now + 6000
    local function ouvi(t) if now < ate and #tostring(t) < 900 then Pala.arquivo("resposta.txt", o.texto .. " -> " .. tostring(t)) end end
    if not Pala.perguntaOuve then onTextMessage(function(_, t) if Pala.perguntaOuve then Pala.perguntaOuve(t) end end) onTalk(function(n, _, _, t) if Pala.perguntaOuve then Pala.perguntaOuve(tostring(n) .. ": " .. tostring(t)) end end) end
    Pala.perguntaOuve = ouvi
    say(o.texto)
  elseif o.acao == "socorro" then Pala.socorroOuvir("X", tostring(o.de), tostring(o.m)) -- treino: faz de conta que um amigo ligado pediu ajuda
  elseif o.acao == "limite" then -- treino do limite de mortes: n = conta, pk = player, ha = segundos atras, zerar = acaba
    Pala.limiteConta()
    if o.zerar then cfg.limite = {} elseif o.n and o.pk then cfg.limite.por[o.pk:lower()] = { nome = o.pk, n = o.n, t = os.time() - (tonumber(o.ha) or 0) } end
    saveConfig()
  elseif o.acao == "atualizar" and Pala.atualizarAgora then Pala.atualizarAgora()
  elseif o.acao == "quest" then Pala.questClique()
  elseif o.acao == "log" and Pala.diarioPedir then Pala.diarioPedir(tostring(o.de), o.arq, o.n)
  elseif o.acao == "recompensa" and Pala.recompensaAgora then Pala.recompensaAgora()
  elseif o.acao == "cofre" and Pala.cofreListar then if o.para then Pala.cofreConfigurar(tostring(o.para), o.de) end if o.agora then Pala.cofreMarcar("ordem") end Pala.cofreListar()
  elseif o.acao == "recusar" and Pala.huntRecusar then Pala.huntRecusar(tostring(o.hunt))
  elseif o.acao == "barrar" and Pala.huntBarrar then Pala.huntBarrar(tostring(o.hunt), tonumber(o.n) or 2)
  elseif o.acao == "parar" then Pala.explorarParar("cancelada")
  elseif o.acao == "medir" then
    if o.zerar then cfg.medidas = {} end
    cfg.medir.depois = o.depois
    Pala.medir(o.lista, o.min, o.maxMortes)
  elseif o.acao == "tasks" and Pala.taskRelatorio then Pala.taskRelatorio()
  elseif o.acao == "pararMedir" then Pala.medirParar("cancelada")
  elseif o.acao == "pacote" then -- caves (.cfg) e caminhos do templo, num arquivo so
    local d = json.decode(g_resources.readFileContents(DIR .. "/pacote.json"))
    local n = 0
    for nome, texto in pairs(d.caves or {}) do
      if nome:find("^[%w_]+$") then g_resources.writeFileContents(configDir .. "/cavebot_configs/" .. nome .. ".cfg", texto) n = n + 1 end
    end
    for nome, passos in pairs(d.rotas or {}) do cfg.rotas[nome] = passos end
    log(n .. " caves instaladas")
    saveConfig()
    schedule(1000, reload)
  elseif o.acao == "melhor" then -- so liga a opcao, sem mexer no char
    cfg.autoCave = true
    Pala.refresh("autoCave")
    saveConfig()
    log("melhor hunt sozinho: ligado")
  elseif o.acao == "piloto" then
    cfg.autoCave, cfg.afk = true, true
    cfg.medir.autoCave = nil
    Pala.refresh("autoCave")
    Pala.refresh("afk")
    if CaveBot.isOff() then Pala.iniciarIda("piloto ligado", true) end
  elseif o.acao == "bugmap" then -- teste: segura as teclas e anota o trajeto
    local gw, chat = modules.game_walking, modules.game_console
    local tinha, antes = chat.isChatEnabled(), cfg.bugmap
    cfg.bugmap = true
    local fim, i = now + #o.dirs * o.ms, 0
    local ini, traj = now, {}
    local function passo()
      if now >= fim then
        gw.smartWalkDirs = {}
        cfg.bugmap = antes
        if tinha then chat.enableChat() end
        return log("bugmap: " .. table.concat(traj, " "))
      end
      local n = math.floor((now - ini) / o.ms) + 1
      if n ~= i then i = n table.insert(traj, "| tecla " .. o.dirs[n] .. ":") end
      gw.smartWalkDirs = { o.dirs[n] }
      gw.smartWalk(o.dirs[n], 100)
      local p = pos()
      local k = p.x .. "," .. p.y
      if traj[#traj] ~= k then table.insert(traj, k) end
      schedule(60, passo)
    end
    passo()
  elseif o.acao == "migrar" then -- copia o bot inteiro para uma pasta com outro nome
    local de, para = configDir, "/bot/" .. o.nome
    if not o.nome:find("^[%w_%-]+$") then return log("migrar: nome invalido") end
    saveConfig()
    local fila, n = {}, 0
    local function listar(rel, novo)
      if not g_resources.directoryExists(para .. novo) then g_resources.makeDir(para .. novo) end
      for _, f in ipairs(g_resources.listDirectoryFiles(de .. rel, false, false)) do
        local r = rel .. "/" .. f
        if g_resources.directoryExists(de .. r) then listar(r, novo .. "/" .. ((o.trocar or {})[f] or f))
        elseif r ~= "/remoto/ordem.json" and not table.contains(o.pular or {}, f) and not g_resources.fileExists(para .. novo .. "/" .. f) then table.insert(fila, { r, novo .. "/" .. f }) end
      end
    end
    listar("", "")
    local function lote()
      for _ = 1, 15 do
        local f = table.remove(fila)
        if not f then return log("migrar: " .. n .. " arquivos em " .. para) end
        g_resources.writeFileContents(para .. f[2], g_resources.readFileContents(de .. f[1]))
        n = n + 1
      end
      schedule(60, lote)
    end
    lote()
  elseif o.acao == "trocarBot" then -- passa a usar a pasta nova, levando as configuracoes de agora
    local function trocar()
      local t = g_game.getAttackingCreature()
      local treino = t and t:getName():lower():find("training")
      if not isInPz() and not treino and (isInFight() or hppercent() < 80) then return schedule(500, trocar) end
      saveConfig()
      local arq = "/storage/profile_" .. g_settings.getNumber("profile") .. ".json"
      schedule(300, function()
        g_resources.writeFileContents("/bot/" .. o.nome .. arq, g_resources.readFileContents(configDir .. arq))
        local lista = modules.game_bot.contentsPanel.config
        lista:addOption(o.nome)
        lista:setCurrentOption(o.nome)
      end)
    end
    trocar()
  elseif o.acao == "aba" then if o.grupo and Pala.gruposUI and Pala.gruposUI[o.nome] then Pala.gruposUI[o.nome](o.grupo) end
    local tabs = modules.game_bot.contentsPanel.botTabs
    tabs:selectTab(tabs:getTab(o.nome))
  elseif o.acao == "jeito" then Pala.mudarJeito(o.jeito)
  elseif o.acao == "dividir" then Pala.naveDividir(o.on ~= false, o.de, o.reforco, o.todos)
  elseif o.acao == "solo" then Pala.naveCadaUm(o.on ~= false)
  elseif o.acao == "nave" then Pala.naveAjustar(o)
  elseif o.acao == "cacar" then
    if Pala.naveMC() then return log("na nave: quem decide a hunt e o lider") end
    if o.cave then CaveBot.setCurrentProfile(o.cave) CaveBot.setOff() end
    Pala.iniciarIda("ordem", true)
  elseif o.acao == "provar" then provar(o)
  elseif o.acao == "boss" and Pala.bossAgora then Pala.bossAgora()
  elseif o.acao == "bossRefazer" and Pala.bossRefazer then Pala.bossRefazer()
  elseif o.acao == "corpo" then abrirCorpo()
  elseif o.acao == "lugar" then anotarLugar("provar.json")
  elseif o.acao == "andar" then CaveBot.setOff() autoWalk({ x = o.x, y = o.y, z = o.z }, 120, { ignoreNonPathable = true, precision = o.p or 0, ignoreCreatures = true, allowUnseen = true })
  elseif o.acao == "olhar" then -- lista o que ha no chao em volta e pergunta ao servidor o que e cada alavanca/placa
    local l, alvos = {}, {}
    local p = pos()
    for x = -9, 9 do for y = -7, 7 do
      local q = { x = p.x + x, y = p.y + y, z = p.z }
      local tile = g_map.getTile(q)
      if tile then
        for _, t in ipairs(tile:getItems()) do
          local id = t:getId()
          table.insert(l, id .. "@" .. chave(q))
          if o.ids and table.contains(o.ids, id) then table.insert(alvos, { t = t, onde = chave(q), id = id }) end
        end
      end
    end end
    local r = {}
    for i, a in ipairs(alvos) do
      schedule(i * 700, function() textos = {} g_game.look(a.t) schedule(600, function() table.insert(r, a.id .. "@" .. a.onde .. " = " .. table.concat(textos, " | ")) gravar("olhar.json", { pos = p, itens = l, r = r }) end) end)
    end
    gravar("olhar.json", { pos = p, itens = l, r = r })
  elseif o.acao == "cacarPlayer" then if o.teste then Pala.cacarTeste(o.nome) elseif o.nome then Pala.cacarPlayer(o.nome) else Pala.pararCaca() end
  elseif o.acao == "exiva" then -- teste: o que o servidor responde
    local fim = now + 4000
    onTextMessage(function(_, t) if now < fim and t:lower():find(o.nome:lower(), 1, true) then log("exiva de " .. pos().x .. "," .. pos().y .. "," .. pos().z .. ": " .. t) end end)
    say('exiva "' .. o.nome .. '"')
  elseif o.acao == "menu" then Pala.abrirMenu()
  elseif o.acao == "irPara" then Pala.irPara(o.aba, o.grupo)
  elseif o.acao == "foco" then Pala.mudarFoco(o.foco)
  elseif o.acao == "placar" then Pala.placarTeste(o.tipo)
  elseif o.acao == "testarParty" then Pala.testarParty()
  elseif o.acao == "testarMw" then Pala.testarMw(o)
  elseif o.acao == "testarHunts" then Pala.testarHunts(o.quantas)
  elseif o.acao == "testarChute" then Pala.testarChute()
  elseif o.acao == "testarPot" then Pala.testarPot(o)
  elseif o.acao == "semMw" then Pala.trocarParede()
  elseif o.acao == "ignorar" then if o.voltar then Pala.pararDeIgnorar() else Pala.ignorarAlvo(o.nome) end
  elseif o.acao == "pararTudo" then Pala.pararTudo()
  elseif o.acao == "templo" then CaveBot.setOff() Pala.irTemplo() end
end)
log("carregou em " .. chave(pos()) .. (E.ativo and " explorando portal " .. tostring(E.i) or ""))
