-- MODO AFK: do templo ate a cave sozinho, e de volta a cacar depois de morrer.
-- O caminho e gravado uma vez por cave e fica guardado na custom (cfg.rotas), nao no arquivo da cave.
-- Diagnostico: cada ida fica registrada em afk_log.txt, na pasta da custom.
Pala.usarAba("Cave")
Pala.titulo("Modo AFK", true)
local status = Pala.texto("")
Pala.switch("afk", "Ir e voltar sozinho", "Ligou o CaveBot no templo, ou morreu cacando: !bless e vai para a cave")

if type(cfg.rotas) ~= "table" then cfg.rotas = {} end

local logs = {}
local function log(text)
  table.insert(logs, os.date("%H:%M:%S") .. "  " .. text)
  if #logs > 300 then table.remove(logs, 1) end
  g_resources.writeFileContents(OdinPasta .. "/afk_log.txt", table.concat(logs, "\n") .. "\n")
end
local function aviso(text) log(text) Pala.aviso(text) end
local function txt(p) return p.x .. "," .. p.y .. "," .. p.z end
local function perto(a, b) return a.z == b.z and getDistanceBetween(a, b) or 999 end

local function cave() return storage._configs and storage._configs.cavebot_configs and storage._configs.cavebot_configs.selected end
local function rota() return cave() and cfg.rotas[cave()] end

-- ---------------------------------------------------------------- gravar
local gravando, ultimo
local botao

local function add(passo) table.insert(gravando.passos, passo) end

onPlayerPositionChange(function(novo, velho)
  if not gravando or not novo or not velho then return end
  if novo.z ~= velho.z or getDistanceBetween(novo, velho) > 1 then
    -- escada ou teleport: guarda onde estava, para onde foi e o lado em que andou
    add({ t = "salto", x = velho.x, y = velho.y, z = velho.z, nx = novo.x, ny = novo.y, nz = novo.z, dir = player:getDirection() })
    ultimo = novo
  elseif not ultimo or getDistanceBetween(ultimo, novo) >= 3 then
    add({ t = "ir", x = novo.x, y = novo.y, z = novo.z })
    ultimo = novo
  end
end)

onUse(function(p)
  if gravando and p.x ~= 0xFFFF and now - (Pala.usoDoBugmap or -1000) > 200 then add({ t = "usar", x = p.x, y = p.y, z = p.z }) end
end)

onTalk(function(name, _, _, text)
  if not gravando or name ~= player:getName() or text:sub(1, 1) ~= "!" then return end
  if text:find("^!templo") or text:find("^!sellall") or text:find("^!bless") or text:find("^!depositall") then return end
  add({ t = "falar", texto = text })
end)

local function pararGravacao()
  gravando = nil
  botao:setText("Gravar caminho")
  botao.tyrSolto = nil
  botao:setColor(Pala.cor("#e9d7a6"))
end

local function comecar()
  local nome = cave()
  if not nome or nome == "Minha_Cave" then return aviso("Escolha a cave na lista do CaveBot primeiro.") end
  if not isInPz() then return aviso("Comece a gravar dentro do templo (PZ).") end
  CaveBot.setOff()
  TargetBot.setOff()
  local p = pos()
  gravando, ultimo = { cave = nome, passos = {} }, p
  add({ t = "ir", x = p.x, y = p.y, z = p.z })
  botao:setText("CHEGUEI: SALVAR")
  botao.tyrSolto = true
  botao:setColor("#ff7a6a")
  aviso("Gravando o caminho de " .. nome .. ". Ande ate a cave e clique em salvar.")
end

local function terminar()
  local p, nome = pos(), gravando.cave
  local menor = 999
  for _, item in ipairs(Config.load("cavebot_configs", nome) or {}) do
    local x, y, z = tostring(item[2]):match("^%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
    if item[1] == "goto" and x then menor = math.min(menor, perto(p, { x = tonumber(x), y = tonumber(y), z = tonumber(z) })) end
  end
  if menor > 15 then return aviso("Voce ainda esta longe da rota da cave " .. nome .. ". Chegue mais perto e clique de novo.") end
  add({ t = "ir", x = p.x, y = p.y, z = p.z })
  cfg.rotas[nome] = gravando.passos
  cfg.afk = true
  Pala.refresh("afk")
  aviso("Caminho de " .. nome .. " salvo (" .. #gravando.passos .. " passos). Modo AFK ligado.")
  for i, s in ipairs(gravando.passos) do log("  " .. i .. " " .. s.t .. " " .. (s.texto or txt(s)) .. (s.nx and (" -> " .. s.nx .. "," .. s.ny .. "," .. s.nz .. " dir " .. s.dir) or "")) end
  pararGravacao()
  saveConfig() -- grava no disco agora
end

botao = Pala.botao("Gravar caminho", function()
  if gravando then terminar() else comecar() end
end)
botao:setTooltip("Uma vez por cave: comece no templo, ande ate a cave e clique de novo para salvar")

-- ---------------------------------------------------------------- ida
local estado, proximo, respostaBless, textoBless = nil, 0, nil, nil
local indice, desde, ultimoPos, falhasDir = 1, 0, nil, 0
local vidaDesde, semGoldDesde

local function parar(motivo, defensivo)
  estado = nil
  if defensivo then cfg.querCacar = false end -- parada de proposito: o guarda nao religa
  Pala.motivoParada = motivo
  cfg.afkVoltar = false
  CaveBot.setOff()
  aviso("AFK parado: " .. motivo)
end

local esperouTask, reescolhi
local function iniciar(motivo, manual, fixa) -- fixa: esta hunt e nenhuma outra, mesmo com PK nela (o char volta para a nave, que esta brigando la)
  if manual then cfg.afkEsperar = 0 end -- voce mandou ir: nao espera o PK sair
  if not fixa and Pala.cacaHunt() ~= cave() and (cfg.autoCave or Pala.huntComPk(cave()) or Pala.huntMatando(cave()) or Pala.huntVazia(cave()) or Pala.huntBarrada(cave()) and cfg.insistir ~= cave()) then Pala.escolherCave() end -- com PK na hunt troca sempre, mesmo com a hunt fixada por voce
  local r = rota()
  if not r then return parar("a cave " .. tostring(cave()) .. " ainda nao tem caminho gravado.") end
  if perto(pos(), r[1]) > 30 then -- fora do templo: vai ate la primeiro, em vez de desistir
    if Pala.noTemplo() then return parar("o caminho de " .. cave() .. " nao comeca no templo.", true) end
    return Pala.voltarTemplo("o caminho de " .. cave() .. " sai do templo", "cave")
  end
  if not manual then cfg.afkEsperar = math.max(tonumber(cfg.afkEsperar) or 0, Pala.limiteEsperar()) end
  CaveBot.setOff()
  TargetBot.setOff()
  cfg.querCacar = true
  estado, proximo, respostaBless = "preparar", now + (Pala.cacaAtiva() and 100 or 1000), nil
  log("INICIO (" .. motivo .. ") cave " .. cave() .. " em " .. txt(pos()))
end

Pala.iniciarIda = iniciar
function Pala.cancelarIda()
  if gravando then pararGravacao() end
  estado, cfg.afkVoltar, cfg.afkEsperar = nil, false, 0
end
function Pala.indo() return estado ~= nil or gravando ~= nil end

Pala.botao("Ir para a cave agora", function()
  if gravando then return aviso("Termine a gravacao primeiro.") end
  iniciar("botao", true)
end)
Pala.botao("Cancelar", function()
  if gravando then pararGravacao() return aviso("Gravacao cancelada.") end
  Pala.pararCave("cancelado por voce")
end)
Pala.switch("afkSemBless", "Ir mesmo sem bless", "Desligado: se o !bless for recusado (sem gold), fica no templo")

local function tem(text, lista)
  for _, s in ipairs(lista) do if text:find(s, 1, true) then return true end end
  return false
end
-- outro comando meu (gold, venda, party) acabou de sair e o servidor nem leu o !bless: pede de novo ate ele responder
onTextMessage(function(_, text)
  if estado ~= "bless" then return end
  log("servidor: " .. text)
  local r = Pala.lerBless(text)
  if r == "ok" then respostaBless = "ok" elseif r == "sem" then respostaBless, textoBless = "recusado", text:lower() end -- so a resposta certa vale: propaganda com a palavra bless ja passou por "ok"
end)

-- quadrados que trocam de lugar (teleporte, escada) de todas as rotas: nunca passar por cima do errado no meio do caminho
if type(cfg.saltoPasso) ~= "table" then cfg.saltoPasso = {} end -- "x,y,z" -> true: precisa do passo a mais; false: troca sozinho ao pisar
local proibidos, proibidosEm = {}, -1e9
local VET8 = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } }
local function evitar(menos)
  if now - proibidosEm > 60000 then
    proibidos, proibidosEm = {}, now
    local chao = {}
    for _, r in pairs(cfg.rotas) do for _, s in ipairs(r) do if s.t == "ir" then chao[txt(s)] = true end end end
    for _, r in pairs(cfg.rotas) do
      for _, s in ipairs(r) do
        if s.t == "salto" then
          local v = VET8[s.dir] or { 0, 0 }
          for _, q in ipairs({ s, { x = s.x + v[1], y = s.y + v[2], z = s.z } }) do if not chao[txt(q)] then proibidos[txt(q)] = true end end
        end
      end
    end
  end
  if not menos or not proibidos[txt(menos)] then return proibidos end
  local l = {}
  for k in pairs(proibidos) do l[k] = true end
  l[txt(menos)] = nil
  return l
end
local function andar(p, precisao, mais)
  return Pala.liso(p, { prec = precisao, mais = mais, fixo = true, raio = 60, dono = "ida", evitar = evitar(p) })
    or Pala.liso(p, { prec = precisao, mais = mais, fixo = true, raio = 60, dono = "ida" })
end

local function avancar()
  indice, desde, falhasDir = indice + 1, now, 0
end

-- marca o monstro mais perto sem parar de andar: as magias saem sozinhas com um alvo
local function revidar()
  if isInPz() then return end
  if g_game.getChaseMode() == 1 then g_game.setChaseMode(0) end -- senao o servidor larga o caminho e vai ate o bicho
  if g_game.isAttacking() then return end
  local p, alvo, d = pos(), nil, nil
  for _, c in ipairs(getSpectators(false)) do
    local q = c:getPosition()
    if c:isMonster() and c:getHealthPercent() > 0 and perto(p, q) <= 6 and (not d or perto(p, q) < d) and canShoot(q, 7) then alvo, d = c, perto(p, q) end
  end
  if alvo then attack(alvo) end
end

-- a chegada da hunt e area protegida: e o melhor lugar para esperar a luta passar e usar o !templo.
-- procura, entre todas as hunts, a chegada (ou a escada de entrada) mais perto de onde o char esta
local chegadaPerto
function Pala.chegadaPerto() return chegadaPerto() end
function chegadaPerto()
  local p, melhor, d = pos(), nil, 130
  for _, r in pairs(cfg.rotas) do
    for i, s in ipairs(r) do
      if s.t == "salto" and i > 3 and s.nz == p.z then
        local q = { x = s.nx, y = s.ny, z = s.nz }
        if perto(p, q) < d then melhor, d = q, perto(p, q) end
      end
    end
  end
  return melhor
end
-- corre para a chegada da cave atual (no andar em que esta). Devolve false se nao tem para onde ir
local recuoEm, naEscada = 0, 0
-- a entrada esta longe (mais de uns 100 passos) ou em outro andar: a busca de caminho nao chega la, e o char ficava parado lutando ate a luta passar,
-- com alguem esperando ajuda. Volta correndo pelos proprios pontos da cave, que ligam a hunt toda na entrada, escadas inclusive
local volta = {} -- hunt -> { pontos, d = quanto falta de cada ponto ate a entrada, vai = proximo ponto }
local function pontosDe(nome)
  if volta[nome] then return volta[nome] end
  local l = {}
  volta[nome] = l
  local ok, itens = pcall(function() return Config.load("cavebot_configs", nome) end)
  for _, item in ipairs(ok and itens or {}) do
    local x, y, z = tostring(item[2]):match("^%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
    if item[1] == "goto" and x then l[#l + 1] = { x = tonumber(x), y = tonumber(y), z = tonumber(z) } end
  end
  local r, e = cfg.rotas[nome], nil
  for _, s in ipairs(type(r) == "table" and r or {}) do if s.t == "salto" then e = { x = s.nx, y = s.ny, z = s.nz } end end
  l.d, l.vai, l.entrada = {}, {}, e
  if not e or #l == 0 then return l end
  local n, dela = #l, {} -- dela[b] = quem chega em b
  for a = 1, n do dela[a] = {} end
  local function liga(a, b, c) dela[b][#dela[b] + 1] = { a, c } end
  for a = 1, n do
    for b = 1, n do
      if a ~= b then
        local seg = b == a % n + 1
        local d = perto(l[a], l[b])
        if d <= 6 then liga(a, b, d + 1)
        elseif d <= 30 and (seg or a == b % n + 1) then liga(a, b, d)
        elseif seg and l[a].z ~= l[b].z and b ~= 1 then liga(a, b, 8) end -- escada: so no sentido em que a cave passa
      end
    end
  end
  for a = 1, n do local d = perto(l[a], e) if d <= 20 then l.d[a] = d end end
  local feito = {}
  for _ = 1, n do
    local b
    for k, d in pairs(l.d) do if not feito[k] and (not b or d < l.d[b]) then b = k end end
    if not b then break end
    feito[b] = true
    for _, v in ipairs(dela[b]) do local d = l.d[b] + v[2] if not l.d[v[1]] or d < l.d[v[1]] then l.d[v[1]], l.vai[v[1]] = d, b end end
  end
  return l
end
local cortado = {}
local function pelaCave() -- true = correndo para a entrada; "perto" = daqui ja da para ir direto; false = nao sei o caminho
  local p, l, i, nota = pos(), nil, nil, nil
  for nome, r in pairs(cfg.rotas) do
    local f = type(r) == "table" and r[#r]
    local x, y = f and (f.nx or f.x), f and (f.ny or f.y)
    if x and math.max(math.abs(x - p.x), math.abs(y - p.y)) <= 450 then
      local c = pontosDe(nome)
      for k, q in ipairs(c) do
        local d = perto(q, p)
        if d <= 25 and c.d and c.d[k] and (cortado[nome .. k] or 0) < now then
          local v = d * 2 + c.d[k] -- o ponto do lado, mas sem voltar para tras
          if not nota or v < nota then l, i, nota = c, k, v l.nome = nome end
        end
      end
    end
  end
  if not i then return false end
  local falta = perto(p, l[i]) + l.d[i]
  if falta <= 90 and l.entrada.z == p.z and not (cortado.direto and now - cortado.direto < 20000) then return "perto" end
  local k = i
  if perto(p, l[k]) <= 2 or l.vai[k] and l[l.vai[k]].z == p.z then
    local soma = perto(p, l[k])
    while l.vai[k] and l[l.vai[k]].z == p.z and soma + perto(l[k], l[l.vai[k]]) <= 40 do soma = soma + perto(l[k], l[l.vai[k]]) k = l.vai[k] end
  end
  local escada = l.vai[k] and l[l.vai[k]].z ~= p.z -- este ponto e a escada: tem de pisar nela
  local alvo = l[k]
  if not l.vai[k] and perto(p, alvo) <= 2 then return "perto" end
  if Pala.liso(alvo, { prec = escada and 0 or 1, fixo = true, raio = 90, dono = "ida", evitar = evitar(alvo) }) then return true end
  if player:isWalking() then return true end
  if autoWalk(alvo, 90, { ignoreNonPathable = true, precision = escada and 0 or 1, allowUnseen = true, allowOnlyVisibleTiles = false, ignoreCreatures = true }) then return true end
  cortado[l.nome .. i] = now + 10000
  return false
end
local semSaida = { t = -1e9 } -- a busca do caminho falhou daqui: refazer a cada meio segundo travava o client 0,5 s por vez e atrasava a cura
local notouSaida, comoSai = -1e9, ""
local function notar(como) -- a cada 3 s, por que ainda nao sai: sem isto so da para adivinhar
  comoSai = como
  if now - notouSaida < 3000 or not Pala.voltando() then return end
  notouSaida = now
  local p, e = pos(), chegadaPerto()
  Pala.arquivo("saida.txt", txt(p) .. " entrada " .. (e and txt(e) .. " a " .. perto(p, e) or "-") .. " | " .. como .. (hasPzLock() and " | PZ LOCK" or "") .. (isInFight() and " | em luta" or "") .. " hp" .. hppercent())
end
function Pala.recuar()
  if isInPz() then return false end
  local alvo = chegadaPerto()
  revidar()
  if alvo and Pala.esperarLock(perto(pos(), alvo)) then notar("parado na porta, PZ lock") return true end
  if now - recuoEm < 200 then return true end
  recuoEm = now
  if not alvo or perto(pos(), alvo) > 40 then
    local v = pelaCave()
    if v == true then notar("correndo pela cave") return true end
    if not alvo then notar("sem caminho") return false end
  end
  if semSaida.p and semSaida.p.z == posz() and now - semSaida.t < semSaida.ms then return false end
  if perto(pos(), alvo) > 1 then naEscada = 0
  else
    naEscada = naEscada + 1
    notar("na entrada, e aqui nao e PZ")
    if naEscada > 6 then return false end -- nao deu para trocar de andar: espera aqui, mas lutando
    -- chegou na escada: sobe/desce para a sala protegida, se der
    for _, d in ipairs({ { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }) do
      local q = { x = posx() + d[1], y = posy() + d[2], z = posz() }
      local cor = g_map.getMinimapColor(q)
      if cor >= 210 and cor <= 213 then autoWalk(q, 3, { ignoreNonPathable = true, precision = 0 }) return true end
    end
    return false
  end
  if Pala.liso(alvo, { prec = 0, fixo = true, raio = 120, dono = "ida", evitar = evitar(alvo) }) then notar("correndo direto") return true end -- foge correndo liso
  if player:isWalking() then return true end
  if autoWalk(alvo, 120, { ignoreNonPathable = true, precision = 1, allowUnseen = true, allowOnlyVisibleTiles = false, ignoreCreatures = true }) then return true end
  cortado.direto = now -- em linha reta nao da: da proxima vez vai pela cave
  semSaida = { t = now, p = pos(), ms = math.min(30000, now - semSaida.t < 60000 and semSaida.ms * 2 or 5000) } -- 5, 10, 20, 30 s
  return false
end

local mira -- ponto do caminho em que estou mirando
local function executar(s)
  local p = pos()
  if s.t == "ir" then
    if perto(p, s) <= 1 then return avancar() end
    if s.z ~= p.z then return end
    -- varios pontos em linha: mira no mais longe (ate 12 sqm), para nao parar em cada um
    local r, j = rota(), indice
    while r[j + 1] and r[j + 1].z == p.z and (r[j + 1].t == "ir" or r[j + 1].t == "salto") and r[j].t == "ir" and perto(p, r[j + 1]) <= 12 do j = j + 1 end
    for k = j, indice + 1, -1 do if perto(p, r[k]) <= 1 and r[k].t == "ir" then indice, desde, falhasDir = k + 1, now, 0 return end end
    if r[j].t == "salto" and perto(p, r[j]) <= 8 then indice, desde, falhasDir = j, now, 0 return andar(r[j], 0, cfg.saltoPasso[txt(r[j])] and r[j].dir or nil) end
    if r[j].t == "salto" then j = j - 1 end
    local function tenta(k) return Pala.liso(r[k], { prec = 1, fixo = true, raio = perto(p, r[k]) + 10, dono = "ida", evitar = evitar() }) end
    -- escolheu um ponto, vai ate perto dele: trocar a cada passo faria ele rodar em volta da pedra
    if mira and mira >= indice and mira <= j and perto(p, r[mira]) > 4 and tenta(mira) then return end
    if mira and mira > indice and mira <= j and perto(p, r[mira]) <= 4 then indice, desde, falhasDir = mira, now, 0 end -- passou ao lado dos anteriores: ja valem
    mira = nil
    for k = j, indice, -1 do if tenta(k) then mira = k return end end
    andar(s, 1)

  elseif s.t == "salto" then
    if perto(p, { x = s.nx, y = s.ny, z = s.nz }) <= 2 then
      if cfg.saltoPasso[txt(s)] == nil then cfg.saltoPasso[txt(s)] = falhasDir > 1 end -- aprendeu como esta passagem funciona
      proximo = now + 60
      return avancar()
    end
    if s.z ~= p.z then return end
    if perto(p, s) == 0 then
      -- esta no ponto exato e nada aconteceu: da o passo que muda de andar
      local dirs = { s.dir, 0, 1, 2, 3 }
      falhasDir = falhasDir + 1
      if falhasDir % 3 == 0 then -- escada de mao, bueiro: precisa usar
        local v = ({ [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } })[s.dir] or { 0, 0 }
        local tile = g_map.getTile({ x = s.x + v[1], y = s.y + v[2], z = s.z })
        local thing = tile and tile:getTopUseThing()
        if thing then use(thing) end
      elseif falhasDir > 1 then g_game.walk(dirs[(falhasDir - 2) % 5 + 1], false) end
      proximo = now + (falhasDir == 1 and Pala.idaVolta() + 130 or falhasDir == 2 and Pala.idaVolta() + Pala.duraPasso(0) + 250 or 800)
    elseif falhasDir > 2 and perto(p, s) == 1 and falhasDir % 3 == 2 then -- em cima da escada e nada: usa onde esta
      falhasDir = falhasDir + 1
      local tile = g_map.getTile(p)
      local thing = tile and tile:getTopUseThing()
      if thing then use(thing) end
      proximo = now + 800
    else
      andar(s, 0, falhasDir == 0 and cfg.saltoPasso[txt(s)] and s.dir or nil)
    end

  elseif s.t == "usar" then
    if perto(p, s) > 1 then
      if s.z == p.z then andar(s, 1) end
      return
    end
    local tile = g_map.getTile({ x = s.x, y = s.y, z = s.z })
    local thing = tile and tile:getTopUseThing()
    if thing then use(thing) end
    proximo = now + 1000
    avancar()

  elseif s.t == "falar" then
    say(s.texto)
    proximo = now + 1500
    avancar()
  end
end

Pala.marcarPerto = revidar
-- cai na sala da entrada (outro andar) com a hunt ligada: entra de novo por onde se entra, sem passar pelo templo
function Pala.reentrar()
  local r, p = rota(), pos()
  if estado or gravando or not r or Pala.noTemplo() then return false end
  for i = #r, 2, -1 do
    local s = r[i]
    if s.t == "salto" and s.z == p.z and s.nz ~= p.z and perto(p, s) <= 25 then
      estado, indice, desde, falhasDir, mira, proximo = "andando", i, now, 0, nil, now
      CaveBot.setOff()
      log("sai da cave em " .. txt(p) .. ": entrando de novo pela passagem " .. txt(s))
      return true
    end
  end
  return false
end
-- no meio do caminho (sala dos teleportes, igual para todas) descobriu que a hunt e outra: segue a rota nova a partir daqui
function Pala.mudarIda(nome)
  local r, p = cfg.rotas[nome], pos()
  if estado ~= "andando" or not r then return false end
  local melhor, d
  for i, s in ipairs(r) do if s.t == "ir" and perto(p, s) <= 60 and (not d or perto(p, s) < d) then melhor, d = i, perto(p, s) end end
  if not melhor then return false end
  CaveBot.setCurrentProfile(nome)
  CaveBot.setOff()
  indice, desde, falhasDir, mira = melhor, now, 0, nil
  log("mudei a ida para " .. nome .. ", passo " .. melhor)
  return true
end

-- preso: tenta seguir de um passo mais a frente que esteja ao alcance
local function pular(r)
  local p = pos()
  for i = #r, indice + 1, -1 do
    local s = r[i]
    if s.t ~= "falar" and perto(p, s) <= 20 and findPath(p, s, 40, { ignoreNonPathable = true, precision = 1, ignoreCreatures = true }) then
      log("preso no passo " .. indice .. " em " .. txt(p) .. ", pulando para o " .. i)
      indice, desde = i, now
      return true
    end
  end
end

macro(50, function()
  local r = rota()
  local texto
  if gravando then texto = "Gravando: " .. #gravando.passos .. " passos"
  elseif estado == "andando" and r then texto = "Indo: passo " .. indice .. " de " .. #r
  elseif estado and os.time() < (cfg.afkEsperar or 0) then texto = "Esperando o PK sair: " .. (cfg.afkEsperar - os.time()) .. "s"
  elseif estado then texto = "Preparando (bless)..."
  elseif r then texto = "Caminho gravado: " .. #r .. " passos"
  else texto = "Sem caminho gravado nesta cave" end
  if status:getText() ~= texto then status:setText(texto) end
  Pala.status = (estado or gravando) and texto or nil

  if not estado then return end
  -- ainda no templo e voce ligou o CaveBot: vai agora. Ja saiu dali por conta propria: a ida nao vale mais
  if estado == "preparar" and r then
    if perto(pos(), r[1]) > 30 then
      estado, cfg.afkVoltar, cfg.afkEsperar = nil, false, 0
      return log("ida cancelada: voce ja saiu do templo")
    elseif CaveBot.isOn() then
      CaveBot.setOff()
      cfg.afkEsperar = 0
      proximo = now
    end
  end
  if now < proximo then return end
  if hppercent() <= 0 then estado = nil return end
  if not r then return parar("a cave mudou no meio do caminho.") end

  if estado == "preparar" then
    if Pala.recompensaSegura() then proximo = now + 500 return end
    if os.time() < (cfg.afkEsperar or 0) then proximo = now + 1000 return end
    if not Pala.temBackpackAberta() and not Pala.bpsOcupado() and getBack() then g_game.open(getBack()) end
    estado, proximo, vidaDesde = "bless", now + (Pala.cacaAtiva() and 100 or 600), nil
    if not Pala.blessOk(Pala.cacaAtiva()) then Pala.pedirBless() end

  elseif estado == "bless" then
    if respostaBless == "esperando" then -- outro char meu esta transferindo
      proximo = now + 1000
      if Pala.esperandoGold() then return end
      respostaBless, proximo = nil, now + 1000
      return Pala.pedirBless(true)
    end
    if respostaBless == "recusado" and not cfg.afkSemBless then
      if tem(textoBless or "", { "money", "gold", "dinheiro", "coin", "0", "k" }) and Pala.faltouGold("o bless", textoBless) then respostaBless = "esperando" return end
      semGoldDesde = semGoldDesde or now -- ninguem conseguiu mandar agora: espera e pede de novo, em vez de desistir de vez
      if now - semGoldDesde < 1200000 then
        respostaBless, proximo = nil, now + 45000
        schedule(43000, function() if estado == "bless" then Pala.pedirBless(true) end end)
        return
      end
      semGoldDesde = nil
      return parar("SEM GOLD para o !bless. Transfira gold para " .. player:getName() .. " ou ligue Ir mesmo sem bless.", true)
    end
    -- SEM BLESS CONFIRMADA NAO SAI, nem para ajudar: bless.lua pede de novo ate o servidor responder. Ja confirmada nesta vida, o socorro sai na hora
    if not Pala.blessOk(Pala.cacaAtiva()) then proximo = now + 100 return end
    -- com vida baixa espera curar, mas nunca para sempre: a cura pode parar antes dos 90%
    if hppercent() < (Pala.cacaAtiva() and 60 or 90) then
      vidaDesde = vidaDesde or now
      if now - vidaDesde < (hppercent() >= 70 and 4000 or 25000) then proximo = now + 500 return end
    end
    if Pala.doandoGold() then proximo = now + 500 return end -- vim trazer gold para outro char
    if Pala.naveReunindo() then proximo = now + 500 return end -- a nave sai junta
    if not estado then return end
    if cfg.autoCave and Pala.cacaHunt() ~= cave() and not reescolhi then -- so agora vejo a nave inteira e as tasks: confere a hunt aqui, e nao 1 min depois, ja la dentro
      reescolhi = true
      local antes = cave()
      Pala.escolherCave()
      if cave() ~= antes then return iniciar("hunt certa para a nave completa") end
    end
    reescolhi = nil
    if cfg.autoCave and Pala.cacaHunt() ~= cave() then -- a lista das tasks chega segundos depois de recarregar: espera aqui no templo e so entao escolhe
      if Pala.taskEspera() then esperouTask, proximo = true, now + 500 return end
      if esperouTask then
        esperouTask = nil
        local antes = cave()
        Pala.escolherCave()
        if cave() ~= antes then return iniciar("a lista das tasks chegou") end
      end
    end
    semGoldDesde = nil
    if not Pala.cacaAtiva() and Pala.bossAntesDeSair() then estado = nil return end
    log("bless confirmada, saindo")
    estado, indice, desde, falhasDir = "andando", 1, now, 0

  elseif estado == "andando" then
    local s = r[indice]
    if not s then
      estado = nil
      cfg.afkVoltar = false
      if Pala.cacaChegou() then return log("cheguei em " .. cave() .. " cacando player") end
      aviso("Cheguei na cave " .. cave() .. "! Comecando a cacar.")
      TargetBot.setOn()
      CaveBot.setOn()
      schedule(300, function() CaveBot.gotoNextWaypointInRange() end) -- ponto da cave mais proximo na ordem
      return
    end
    -- parado muito tempo no mesmo lugar?
    local p = pos()
    if not ultimoPos or perto(p, ultimoPos) > 0 then ultimoPos, desde = p, now end
    local parado = now - desde
    -- um PK me pegou no caminho: a ida e o revide mandavam andar ao mesmo tempo, um para cada lado. Briga primeiro, a ida continua depois
    if Pala.revidando() and not Pala.cacaAtiva() and not isInPz() and not (Pala.revideSemPista and Pala.revideSemPista()) then desde = now return end
    -- monstro no caminho: revida andando (as magias saem sozinhas com um alvo marcado)
    if Pala.cacaCorre() then Pala.correrDireto(s.x and s) elseif not isInPz() then revidar() end
    if parado > 12000 and not pular(r) and parado > 30000 then
      return parar("travei no passo " .. indice .. " de " .. #r .. " (" .. s.t .. " " .. (s.texto or txt(s)) .. "), estou em " .. txt(p) .. ".")
    end
    executar(s)
  end
end)

-- ligou o CaveBot dentro do templo: vai pelo caminho gravado
local carregou = now
macro(500, function()
  if cfg.afkVoltar and now - carregou < 4000 then return end -- volta da morte, tratada la embaixo
  if not cfg.afk or estado or gravando or CaveBot.isOff() or not isInPz() then return end
  local r = rota()
  if r and perto(pos(), r[1]) <= 30 then iniciar("CaveBot ligado no templo", true) end
end)

-- ---------------------------------------------------------------- morte
local morto = nil
macro(500, function()
  local janela = modules.game_playerdeath.deathWindow
  if hppercent() > 0 and not janela then morto = nil return end
  if not morto then
    morto = now
    local pk = Pala.quemMeMatou()
    Pala.contarMorte(pk)
    if gravando then pararGravacao() end
    local pkNaHunt = pk ~= nil and Pala.huntAqui() ~= nil -- brigando na mao tambem conta
    if (CaveBot.isOn() or estado or pkNaHunt) and not Pala.medindo() then Pala.huntMatou(pk) end
    if not cfg.afk or Pala.medindo() or Pala.explorando() or Pala.bossando() then return end
    local recentes = {}
    for _, t in ipairs(type(cfg.afkMortes) == "table" and cfg.afkMortes or {}) do
      if os.time() - t < 3600 then table.insert(recentes, t) end
    end
    table.insert(recentes, os.time())
    cfg.afkMortes = recentes
    cfg.afkVoltar = rota() ~= nil and (CaveBot.isOn() or estado ~= nil or (pkNaHunt or cfg.querCacar == true and not (type(cfg.caca) == "table" and not cfg.caca.tinha)) and not Pala.naveMC()) -- querCacar: voltando ao templo ou ajudando alguem o CaveBot esta desligado
    cfg.afkEsperar = 0 -- morreu: sai na hora, so que para outra hunt (Pala.huntMatou)
    log("MORREU" .. (pk and " para " .. pk or "") .. " (" .. #recentes .. " na ultima hora), voltar: " .. tostring(cfg.afkVoltar))
  elseif cfg.afk and cfg.afkVoltar and janela and now - morto >= 3000 then
    morto = now + 10000
    janela.onEnter() -- o mesmo que clicar em OK
  end
end)

schedule(2500, function()
  if not cfg.afk or not cfg.afkVoltar or estado then return end
  local r = rota()
  if r and perto(pos(), r[1]) > 30 then cfg.afkVoltar = false return end -- ja esta fora do templo, nada a refazer
  if #(cfg.afkMortes or {}) >= 10 then
    -- nao para nem espera: foi pedido assim. Quem segura as idas atras de PK e o limite.lua
    local n = #cfg.afkMortes
    cfg.afkMortes, cfg.afkPausa = {}, nil -- sem pausa: cada morte ja troca de hunt
    Pala.arquivo("piloto.txt", n .. " mortes em 1 hora: sigo sem pausa, em outra hunt")
  end
  iniciar("depois da morte")
end)
