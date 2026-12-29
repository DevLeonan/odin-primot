-- BOSSES: cada boss da Boss Room e individual (um char por vez na sala) e espera 12 h, contadas de quando voce ENTRA.
-- A nave se desfaz no templo, cada char faz os seus do mais fraco ao mais forte e para no primeiro que nao aguentar. Quando todos acabam, voltam para a hunt.
-- Tudo aqui foi lido no jogo: o teleporte do templo, os nichos, a mensagem de espera e a porta de saida dentro da sala.
Pala.usarAba("Cave")
for k, v in pairs({ bossAuto = true, bossFuga = 25 }) do if cfg[k] == nil then cfg[k] = v end end
if type(cfg.boss) ~= "table" then cfg.boss = {} end
local B = cfg.boss
if B.v ~= 2 then B.v, cfg.bossFuga = 2, 25 end
for _, k in ipairs({ "prox", "nao", "pede", "feito", "trava" }) do if type(B[k]) ~= "table" then B[k] = {} end end
if B.run ~= nil and type(B.run) ~= "table" then B.run = nil end

local TEMPLO, HUB = { x = 2045, y = 2045, z = 7 }, { x = 96, y = 184, z = 9 }
local ESPERA = 43200 -- 12 h
local LISTA = {} -- do mais fraco ao mais forte: nome, coluna, lado (N = nicho de cima), vida
for _, l in ipairs({
  { 100, "N", "Sight of Surrender", 108, "Grand Master Oberon", 111, "Darklight Vanguard", 117 },
  { 100, "S", "True Asura", 108, "Scarlett Etzel", 111, "Urmahlullu", 114, "Knowledge Raider", 117, "The Dread Maiden", 120 },
  { 150, "N", "Magma Bubble", 120, "Lokathmor", 114 }, -- a mesma vida dos outros, mas batem muito mais
  { 220, "N", "Murcion", 84, "Vemiath", 81 }, { 220, "S", "Zamrithar", 84, "Ichgahal", 81 },
  { 400, "N", "Massacre", 78, "Orshabaal", 75 }, { 400, "S", "Lurokahn", 78, "Morgaroth", 75 },
  { 700, "N", "Ferumbras", 72, "Bloodjaw", 69 }, { 700, "S", "Ghazbaran", 72, "Gazharagoth", 69, "Bakragore", 66 },
  { 1300, "N", "Morshabaal", 66 }, { 2000, "S", "Elite Boss", 63 },
}) do
  for i = 3, #l, 2 do
    local n = l[2] == "N"
    LISTA[#LISTA + 1] = { nome = l[i], hp = l[1], porta = { x = l[i + 1], y = n and 180 or 186, z = 9 }, frente = { x = l[i + 1], y = n and 181 or 185, z = 9 }, dir = n and 0 or 2 }
  end
end
Pala.bossLista = LISTA
-- o level que cada porta cobrou no jogo (27/12): ninguem mais precisa ir la para descobrir
local PEDE = { Murcion = 700, Vemiath = 700, Zamrithar = 700, Ichgahal = 700, Massacre = 1000, Orshabaal = 1000, Lurokahn = 1000, Morgaroth = 1000,
  Ferumbras = 1200, Bloodjaw = 1200, Ghazbaran = 1200, Gazharagoth = 1200, Bakragore = 1500, Morshabaal = 1500 }

local function anota(t) Pala.arquivo("boss.txt", t) end
local function perto(a, b) return a.z == b.z and math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) or 999 end
local function igual(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end
local function noHub() local p = pos() return p.z == 9 and p.x >= 58 and p.x <= 126 and p.y >= 174 and p.y <= 194 end
local function hora() return os.time() end
local function tempo(s) s = math.max(0, math.floor(s)) return s >= 3600 and string.format("%dh%02d", math.floor(s / 3600), math.floor(s % 3600 / 60)) or math.floor(s / 60) .. " min" end

-- ---------------------------------------------------------------- o que eu posso fazer
-- o que cada um larga (58 bosses contados em 26 a 28/12): boss coins por morte. Entre os que ja me venceram, tento primeiro os que mais pagam
local PAGA = { ["The Dread Maiden"] = 0.83, ["Sight of Surrender"] = 0.8, ["True Asura"] = 0.78, ["Magma Bubble"] = 0.75, ["Darklight Vanguard"] = 0.67, Urmahlullu = 0.6, ["Scarlett Etzel"] = 0.44 }
local function serve(b) -- level que a porta pede, e boss que ja me venceu. Fugi vivo: tento de novo assim que liberar. Morri 2 vezes seguidas nele, ou nem arranhei: 10 levels acima ou 2 dias
  if math.max(tonumber(B.pede[b.nome]) or 0, PEDE[b.nome] or 0) > lvl() then return false end
  if (tonumber(B.trava[b.nome]) or 0) > hora() then return false end -- pede outra coisa (terminar todas as tasks): tento de novo amanha
  local f = B.nao[b.nome]
  if type(f) == "table" and ((tonumber(f.mortes) or 0) >= 2 or (tonumber(f.hp) or 0) >= 90) and lvl() < (tonumber(f.lvl) or 0) + 10 and hora() - (tonumber(f.t) or 0) < 172800 then return false end
  return true
end
local function doDia() -- bosses mortos e boss coins de hoje
  local d = os.date("%d/%m")
  if type(B.dia) ~= "table" or B.dia.d ~= d then B.dia = { d = d, n = 0, m = 0 } end
  return B.dia
end
local function falta(b) return math.max(0, (tonumber(B.prox[b.nome]) or 0) - hora()) end
function Pala.bossConta() -- prontos agora, quantos eu faco, segundos ate o proximo
  local n, tot, prox = 0, 0, nil
  for _, b in ipairs(LISTA) do
    if serve(b) then
      tot = tot + 1
      local f = falta(b)
      if f <= 0 then n = n + 1 else prox = math.min(prox or f, f) end
    end
  end
  return n, tot, prox
end

-- ---------------------------------------------------------------- estado da rodada
local carregou, pausou = now, -1e9
local fase, desde, alvo = nil, now, nil -- vir, escolher, entrar, lutar, loot, sair, esperar
local luta = nil -- { t0, visto, hp, sumiu, onde, meuMin }
local ocupado, texto, textoEntrada = {}, "", ""
local function mudar(f) fase, desde = f, now end
local function dentro() return fase == "lutar" or fase == "loot" or fase == "sair" and not isInPz() end
function Pala.bossando() return type(B.run) == "table" end
function Pala.bossSala() return Pala.bossando() and dentro() end
function Pala.bossTexto() return texto end
-- MC: enquanto o lider faz os bosses ninguem segue ele, senao entrava na sala de um boss atras dele e gastava as 12 h a toa
function Pala.bossSegura()
  if Pala.bossando() then return texto end
  local L = Pala.naveMC() and Pala.naveLider()
  if L and type(L.boss) == "table" and L.boss.ativa and isInPz() and (noHub() or Pala.noTemplo()) then return "BOSS: esperando o lider" end
end
function Pala.bossEstado() -- vai no arquivo da nave
  local r = B.run
  local n, tot = Pala.bossConta()
  if type(r) == "table" then return { id = r.id, ativa = true, fim = r.fim, sala = dentro() or nil, nome = (fase == "entrar" or dentro()) and alvo and alvo.nome or nil, n = n, tot = tot, on = cfg.bossAuto or nil, pausa = r.pausa } end
  return { id = B.fez, fim = true, n = n, tot = tot, on = cfg.bossAuto or nil, resta = B.resta }
end
local function souMC() return Pala.naveMC() end
local function mcs() -- os MCs da minha nave que estao no ar
  local l = {}
  if souMC() or not Pala.naveOn() then return l end
  local G = Pala.naveGrupo()
  for _, nome in ipairs(type(G) == "table" and G.membros or {}) do local s = Pala.naveVivo(nome) if s then l[#l + 1] = s end end
  return l
end

local function comecar(id, motivo)
  local solta = type(cfg.caca) ~= "table"
  B.run = { id = id, t = hora(), n = 0, moedas = 0, cacava = solta and (CaveBot.isOn() or cfg.querCacar == true) or nil }
  B.resta, alvo, luta, ocupado = nil, nil, nil, {}
  mudar("vir")
  anota("COMECEI (" .. motivo .. "): " .. Pala.bossConta() .. " bosses prontos, level " .. lvl())
  Pala.aviso("BOSSES: " .. (souMC() and "saindo da nave para fazer os meus." or "a nave se separa e cada um faz os seus."), "ok")
  saveConfig()
end
local function acabar(motivo)
  local r = B.run
  if type(r) ~= "table" then return end
  B.fez, B.run, B.ultima = r.id, nil, hora()
  if (r.moedas or 0) > 0 then Pala.cofreMarcar("bosses") end
  mudar(nil)
  texto, alvo, luta = "", nil, nil
  if TargetBot.isOn() then TargetBot.setOff() end
  g_game.cancelAttackAndFollow()
  anota("ACABEI (" .. motivo .. "): " .. (r.n or 0) .. " bosses, " .. (r.moedas or 0) .. " boss coins em " .. tempo(hora() - r.t))
  saveConfig()
end
function Pala.bossRefazer() B.fez, B.nao, B.resta = nil, {}, true saveConfig() end -- ordem remota
function Pala.bossParar(motivo)
  if not Pala.bossando() then return end
  B.resta = nil
  B.parouEm = hora() -- voce parou: hoje ele nao comeca de novo sozinho
  acabar(tostring(motivo))
  Pala.aviso("BOSSES: parei.")
end
local function fimDaMinha(motivo) -- terminei os meus: o MC volta para a nave, o lider espera os outros
  local r = B.run
  anota("fim dos meus: " .. motivo)
  Pala.aviso("BOSSES: " .. motivo .. ". " .. (r.n or 0) .. " feitos.", "ok")
  if souMC() then return acabar(motivo) end
  r.fim, r.motivo, r.fimEm = true, motivo, hora()
  mudar("esperar")
  saveConfig()
end
-- alguem da nave precisa de ajuda: ninguem larga um boss no meio (as 12 h ja contaram). Termina o atual e vai
function Pala.bossLargar(motivo)
  local r = B.run
  if type(r) ~= "table" then return true end
  if not r.pausa then anota("PAUSA: " .. motivo) end
  r.pausa, r.pausaEm = true, now
  if dentro() then return false end
  for _, s in ipairs(mcs()) do if type(s.boss) == "table" and s.boss.sala then return false end end
  local tinha = r.cacava
  acabar("pausa: " .. motivo)
  B.resta, B.fez, pausou = Pala.bossConta() > 0 or nil, nil, now
  if tinha then cfg.querCacar = true end
  return true
end

-- ---------------------------------------------------------------- a hora de ir
local primeiroPronto
if type(cfg.pvpVisto) ~= "number" then cfg.pvpVisto = 0 end -- brigou ou foi ajudar ha menos de 10 min: a nave nao se separa agora. Hora do relogio: morrer recarrega o bot e apagava isto
macro(1000, function() if Pala.revidando() or Pala.pvpAtivo() or Pala.cacaAtiva() then cfg.pvpVisto = os.time() end end)
local function ocupadoComOutra()
  return Pala.revidando() or Pala.pvpAtivo() or Pala.cacaAtiva() or type(cfg.caca) == "table" or Pala.medindo() or Pala.voltando() or Pala.indo() or Pala.comprandoStamina() or Pala.recarregando
    or Pala.explorando() or hppercent() <= 0
end
local function verificar(noTemplo)
  if Pala.bossando() or Pala.questAtiva() or not cfg.bossAuto or not cfg.afk or souMC() or os.time() - cfg.pvpVisto < 180 then return end
  if noTemplo then if type(cfg.caca) == "table" or Pala.medindo() or Pala.recarregando or hppercent() <= 0 then return end
  elseif CaveBot.isOff() or isInPz() or now - carregou < 60000 or ocupadoComOutra() then return end
  if B.parouEm and hora() - B.parouEm < 21600 then return end
  local resta, algum, todos = B.resta, false, true
  local function ver(n, tot, r)
    resta = resta or r
    if tot > 0 then
      if n > 0 then algum = true end
      if n < tot then todos = false end
    end
  end
  local meus, total = Pala.bossConta()
  ver(meus, total)
  for _, s in ipairs(mcs()) do local x = s.boss if type(x) == "table" and x.on then ver(tonumber(x.n) or 0, tonumber(x.tot) or 0, x.resta) end end
  if algum and not todos then primeiroPronto = primeiroPronto or now else primeiroPronto = nil end
  -- liberou algum: espera 15 min pelos outros e vai. Ja estou no templo com a nave: faz na hora. Os que sobraram da ultima rodada (porta ocupada), 1 h depois
  local descanso = hora() - (tonumber(B.ultima) or 0) > 3600
  if algum and (todos or descanso and (noTemplo or now - primeiroPronto > 900000)) or resta and now - pausou > 90000 then
    primeiroPronto = nil
    comecar(hora(), resta and "faltaram alguns" or "todos liberados")
    return true
  end
end
macro(3000, function() verificar(false) end)
function Pala.bossAntesDeSair() if verificar(true) ~= true then return false end cfg.afkVoltar = false saveConfig() return true end -- sem isto, relogar no meio dos bosses mandava para a hunt ao mesmo tempo -- ja estou no templo com a nave: faz agora, em vez de ir para a hunt e voltar em seguida
function Pala.bossAgora() -- botao
  if Pala.bossando() then return Pala.bossParar("botao") end
  if souMC() then return Pala.aviso("Este char segue o lider. Use o botao no " .. tostring(Pala.liderNave()) .. ".") end
  if Pala.revidando() or Pala.pvpAtivo() then return Pala.aviso("Em briga agora nao.") end
  local n, _, prox = Pala.bossConta()
  for _, s in ipairs(mcs()) do if type(s.boss) == "table" then n = n + (tonumber(s.boss.n) or 0) end end
  if n == 0 then return Pala.aviso("Nenhum boss liberado. O proximo em " .. tempo(prox or 0) .. ".") end
  if Pala.medindo() then Pala.medirParar("fui fazer os bosses") end
  B.parouEm = nil
  Pala.largarVolta()
  local tinha = Pala.cacando() or cfg.querCacar
  Pala.cancelarIda()
  comecar(hora(), "botao")
  B.run.cacava = tinha or nil
end

-- MC: o lider comecou a rodada. So me solto no templo ou na sala dos bosses: no meio da hunt, sozinho, eu morreria
macro(500, function()
  if Pala.bossando() or not souMC() or not cfg.bossAuto or hppercent() <= 0 then return end
  local L = Pala.naveLider()
  local x = L and L.boss
  if type(x) ~= "table" or not x.ativa or x.pausa or B.fez == x.id or hora() - (tonumber(x.id) or 0) > 7200 then return end
  if not Pala.noTemplo() and not (noHub() and isInPz()) then return end
  if Pala.bossConta() == 0 then B.fez = x.id return end
  comecar(x.id, "o lider chamou")
end)

-- ---------------------------------------------------------------- o que o servidor responde
local function numeros(t) local h, m, s = t:match("(%d+)%s*hora"), t:match("(%d+)%s*minuto"), t:match("(%d+)%s*segundo") return (tonumber(h) or 0) * 3600 + (tonumber(m) or 0) * 60 + (tonumber(s) or 0), h or m or s end
local function recusa(l) return not l:find("sala") and (l:find("precis") or l:find("necess") or l:find("requer") or l:find("n[a\227]o pode")) and true or false end -- aviso solto do servidor nao conta
onTextMessage(function(_, t)
  if not Pala.bossando() or type(t) ~= "string" or not alvo then return end
  local l = t:lower()
  if fase == "entrar" then
    if l:find("^you see") or l:find("hitpoints") or l:find("^loot") or l:find("^using") then return end
    if l:find("aguarde") and l:find("boss") then
      local s, ok = numeros(l)
      if ok then B.prox[alvo.nome] = hora() + s + 2 return end
    end
    if l:find("task") and l:find("boss") and recusa(l) then
      B.trava[alvo.nome] = hora() + 604800 -- todas as tasks levam meses: conferir todo dia so tirava a nave da hunt
      anota(alvo.nome .. " so abre com todas as tasks feitas: nao tento mais por 7 dias")
      return saveConfig()
    end
    if not l:find("advanced") and (l:find("level") or l:find("n[i\237]vel")) then
      local n = tonumber(l:match("level%D-(%d+)") or l:match("n[i\237]vel%D-(%d+)") or l:match("(%d+)"))
      if n and n > lvl() and n < 5000 then B.pede[alvo.nome] = n anota(alvo.nome .. " pede level " .. n .. ": " .. t) return end
    end
    if not l:find("online") and not l:find("exhausted") and not l:find("wait a few") and not l:find("bless") and not l:find("^message sent") and not l:find("not possible") and not l:find("gold") then textoEntrada = t:sub(1, 160) end
  elseif luta and not l:find("hitpoints") and not l:find("exhausted") and not l:find("^using") and not l:find("^message sent") and not l:find("not online") and (l:find("experience") or l:find("boss room")) then
    luta.ult = t:sub(1, 200)
    if l:find("experience points") and (luta.hp or 100) <= 25 then luta.morreu = luta.morreu or now end
  end
  if luta and fase ~= "entrar" and l:find("^loot of") and l:find(alvo.nome:lower(), 1, true) then
    luta.morreu = luta.morreu or now
    luta.loot = t:sub(1, 200)
  end
end)

-- ---------------------------------------------------------------- andar
local andei = 0
local function ate(p, pausa)
  if player:isWalking() or now - andei < (pausa or 600) then return end
  andei = now
  autoWalk(p, 120, { ignoreNonPathable = true, precision = 0, ignoreCreatures = true, allowUnseen = true })
end
local function atravessar(frente, dir) -- pisa no quadrado da frente e da um passo para dentro
  if igual(pos(), frente) then
    if now - andei >= 700 and not player:isWalking() then andei = now g_game.walk(dir) end
  else ate(frente) end
end
local PASSO = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
local function saida() -- a porta de volta: teleporte dentro da sala
  local p, melhor, md = pos(), nil, 99
  for x = -9, 9 do for y = -7, 7 do
    local q = { x = p.x + x, y = p.y + y, z = p.z }
    local tile = g_map.getTile(q)
    if tile then
      for _, t in ipairs(tile:getItems()) do if t:getId() == 1949 and perto(p, q) < md then melhor, md = q, perto(p, q) end end
    end
  end end
  return melhor
end
local falou = -1e9
local function sairDaSala() -- pela porta; sem porta a vista, !templo quando a luta acabar
  local q = saida()
  local p = pos()
  if q then
    for d = 0, 3 do if p.x + PASSO[d][1] == q.x and p.y + PASSO[d][2] == q.y then if now - andei >= 350 then andei = now g_game.walk(d) end return end end
    local melhor, md
    for d = 0, 3 do -- quadrado livre ao lado da porta
      local f = { x = q.x - PASSO[d][1], y = q.y - PASSO[d][2], z = q.z }
      local tile = g_map.getTile(f)
      if tile and tile:isWalkable() and (not md or perto(p, f) < md) then melhor, md = f, perto(p, f) end
    end
    if melhor then ate(melhor, 350) end
  end
  if (not q or now - desde > 12000) and not isInFight() and now - falou > 5000 then falou = now say("!templo") end
end

-- ---------------------------------------------------------------- loot: abre o corpo do boss e guarda tudo
local corpo = nil
local function mochilas() -- as que estao abertas
  local l = {}
  for id, c in pairs(getContainers()) do local bi = c:getContainerItem() if bi and bi:isPickupable() then l[#l + 1] = { id = id, c = c } end end
  table.sort(l, function(a, b) return a.id < b.id end)
  return l
end
local function lugarPara(it) -- onde guardar: monte igual, espaco livre, dentro de uma BP fechada. nil = nao achei; "abrindo" = abri mais uma BP para procurar nela
  local f = corpo.falhou
  local bps = mochilas()
  for _, b in ipairs(bps) do
    for i, x in ipairs(b.c:getItems()) do
      local k = "m" .. b.id .. "." .. Pala.bpsGeracao(b.id) .. ":" .. i .. ":" .. it:getId() .. ":" .. it:getCount()
      if it:isStackable() and x:getId() == it:getId() and x:getCount() + it:getCount() <= 100 and not f[k] then return b.c:getSlotPosition(i - 1), k end
    end
  end
  for _, b in ipairs(bps) do
    local k = "l" .. b.id .. "." .. Pala.bpsGeracao(b.id) .. ":" .. b.c:getItemsCount()
    if b.c:getItemsCount() < b.c:getCapacity() and not f[k] then return b.c:getSlotPosition(b.c:getItemsCount()), k end
  end
  for _, b in ipairs(bps) do -- BP fechada dentro de outra: soltar o item em cima dela guarda la dentro, sem abrir
    for i, x in ipairs(b.c:getItems()) do
      local k = "d" .. b.id .. ":" .. i .. ":" .. x:getId()
      if x:isContainer() and x:isPickupable() and not f[k] then return b.c:getSlotPosition(i - 1), k end
    end
  end
  -- nenhuma das que vejo serviu: abre todas, uma por uma, inclusive as de dentro das de dentro, ate achar lugar
  local nome = "loot" .. (it:isStackable() and it:getId() or "")
  if corpo.busca ~= nome then Pala.bpsFim(corpo.busca) corpo.busca = nome end
  local r = Pala.bpsBusca(nome, function(c, id)
    if c:getItemsCount() < c:getCapacity() and not f["l" .. id .. "." .. Pala.bpsGeracao(id) .. ":" .. c:getItemsCount()] then return true end
    if it:isStackable() then
      for i, x in ipairs(c:getItems()) do
        if x:getId() == it:getId() and x:getCount() + it:getCount() <= 100 and not f["m" .. id .. "." .. Pala.bpsGeracao(id) .. ":" .. i .. ":" .. it:getId() .. ":" .. it:getCount()] then return true end
      end
    end
  end)
  if r == "procurando" or r == "achei" then return "abrindo" end
end
local function pegarLoot() -- true = acabou
  if not corpo then
    corpo = { t = now, abri = -1e9, vezes = 0, peguei = {}, falhou = {}, larguei = {} }
  end
  if now - corpo.t > 60000 or corpo.vazio and now - corpo.vazio > 600 then return true end
  local onde = luta and luta.onde
  if not onde or perto(pos(), onde) > 8 then return now - corpo.t > 1500 end
  local aberto
  for _, c in pairs(getContainers()) do
    local item = c:getContainerItem()
    if item and not item:isPickupable() then aberto = c end
  end
  if aberto then
    corpo.abriu = true
    local l, tem = aberto:getItems(), {}
    for i, x in ipairs(l) do tem[i] = x:getId() .. "x" .. x:getCount() end
    tem = table.concat(tem, ",")
    local m = corpo.movi
    if m then -- a ultima ordem deu certo? So conto o que saiu mesmo do corpo
      if tem ~= m.tem then
        corpo.peguei[m.id] = (corpo.peguei[m.id] or 0) + m.n
        corpo.movi = nil
      elseif now - m.t > 1100 then corpo.falhou[m.k], corpo.movi = true, nil -- recusou: aquela BP esta cheia, tento a proxima
      else return false end
    end
    if #l == 0 then corpo.vazio = corpo.vazio or now return false end
    if now - (corpo.passo or -1e9) < 300 then return false end
    corpo.passo = now
    for _, it in ipairs(l) do
      local n = it:getId() .. "x" .. it:getCount()
      if not corpo.larguei[n] then
        local q, k = lugarPara(it)
        if q == "abrindo" then return false end
        if q then
          corpo.movi = { t = now, id = it:getId(), n = it:getCount(), k = k, tem = tem }
          g_game.move(it, q, it:getCount())
          return false
        end
        corpo.larguei[n], corpo.cheia = true, true -- procurei em todas: nao cabe em nenhuma
      end
    end
    return true
  end
  if corpo.abriu then
    if corpo.vazio or (corpo.reabri or 0) >= 2 then return true end
    corpo.reabri, corpo.abriu, corpo.abri, corpo.movi = (corpo.reabri or 0) + 1, nil, now - 600, nil
  end
  if now - corpo.abri < 1100 then return false end
  local achei
  for r = 0, 2 do
    for x = -r, r do for y = -r, r do
      if not achei and math.max(math.abs(x), math.abs(y)) == r then
        local q = { x = onde.x + x, y = onde.y + y, z = onde.z }
        local tile = g_map.getTile(q)
        local t = tile and tile:getTopUseThing()
        if t and t:isItem() and t:isContainer() and not t:isPickupable() then achei = { t = t, q = q } end
      end
    end end
  end
  if not achei then return now - corpo.t > 3500 end
  corpo.abri, corpo.vezes = now, corpo.vezes + 1
  if perto(pos(), achei.q) > 1 then autoWalk(achei.q, 20, { ignoreNonPathable = true, precision = 1, ignoreCreatures = true }) corpo.abri = now - 700
  else g_game.open(achei.t, nil) end
  return corpo.vezes > 12
end

-- ---------------------------------------------------------------- escolher o proximo
local function daNave() -- os outros chars, com o lider
  local l, tem = {}, { [player:getName()] = true }
  local function por(s) if s and s.nome and not tem[s.nome] then tem[s.nome] = true l[#l + 1] = s end end
  if souMC() then por(Pala.naveLider()) end
  for _, s in ipairs(Pala.naveEstados()) do por(s) end
  return l
end
local function outrosEm() -- boss que outro char meu esta fazendo agora
  local l = {}
  for _, s in ipairs(daNave()) do if type(s.boss) == "table" and s.boss.nome and s.nome ~= player:getName() then l[s.boss.nome] = true end end
  return l
end
local function minhaVez() -- cada um comeca num boss diferente, para nao disputar a mesma porta
  local nomes, eu = { player:getName() }, 1
  for _, s in ipairs(daNave()) do if s.nome and s.nome ~= player:getName() then nomes[#nomes + 1] = s.nome end end
  table.sort(nomes)
  for i, n in ipairs(nomes) do if n == player:getName() then eu = i end end
  return eu
end
local function proximo() -- boss, ou nil e quantos segundos vale a pena esperar
  local com, espera = outrosEm(), nil
  local faixa = nil
  local livres, revanche = {}, {}
  for _, b in ipairs(LISTA) do
    local perdeu = type(B.nao[b.nome]) == "table"
    if perdeu then -- ja me venceu: fica para o fim, depois de garantir os outros, e nunca duas vezes na mesma rodada
      if serve(b) and falta(b) <= 0 and not com[b.nome] and not (ocupado[b.nome] and (ocupado[b.nome].n >= 3 or ocupado[b.nome].ate > now)) then revanche[#revanche + 1] = b end
    elseif faixa and b.hp > faixa or B.run.teto and b.hp > B.run.teto then -- os mais fortes so depois dos desta vida, e nunca acima de um que me venceu agora
    elseif serve(b) then
      local f = falta(b)
      if f <= 0 then
        local o = ocupado[b.nome]
        if com[b.nome] then faixa, espera = b.hp, 5 -- outro char meu esta la dentro: sai em 1 min
        elseif o and o.n >= 3 then -- outro player nao larga a porta: fica para a proxima
        elseif o and o.ate > now then espera = 5 -- tento os outros enquanto isso
        else faixa = b.hp livres[#livres + 1] = b end
      elseif f <= 90 then faixa, espera = b.hp, math.min(espera or 999, f) end
    end
  end
  if #livres == 0 and not espera and #revanche > 0 then
    table.sort(revanche, function(x, y) local a, c = PAGA[x.nome] or 0, PAGA[y.nome] or 0 if a ~= c then return a > c end return x.nome < y.nome end)
    return revanche[1]
  end
  if #livres == 0 then return nil, espera end
  return livres[(minhaVez() - 1) % #livres + 1]
end

local function perdi(motivo) -- nao aguentei: paro aqui, e este boss so de novo mais forte
  local r = B.run
  local antes = type(B.nao[alvo.nome]) == "table" and B.nao[alvo.nome] or {}
  local morreu = motivo:find("^morri") ~= nil
  B.nao[alvo.nome] = { lvl = lvl(), t = hora(), m = motivo, hp = luta and luta.hp or nil, mortes = morreu and (tonumber(antes.mortes) or 0) + 1 or 0 }
  anota("NAO AGUENTEI " .. alvo.nome .. ": " .. motivo .. (luta and luta.hp and ", ele ficou com " .. luta.hp .. "%" or ""))
  r.dentro, r.perdi = nil, (r.perdi or 0) + 1
  r.teto = math.min(r.teto or 9999, alvo.hp)
  r.limite = "meu limite foi " .. alvo.nome
  if r.perdi >= 7 or (r.mortes or 0) >= 2 then r.parar = r.limite end
  g_game.cancelAttackAndFollow()
  saveConfig()
end

-- ---------------------------------------------------------------- a rodada
local janelaEm, apertou, hubDesde, reuniu = nil, nil, nil, now
local function diz(t) texto = t end
macro(200, function()
  local r = B.run
  if type(r) ~= "table" then return end
  if hora() - r.t > 7200 then return acabar("passou de 2 h") end
  -- morri
  local janela = modules.game_playerdeath.deathWindow
  if hppercent() <= 0 or janela then
    if r.dentro then
      r.mortes = (r.mortes or 0) + 1
      for _, b in ipairs(LISTA) do if b.nome == r.dentro then alvo = b end end
      if alvo then perdi("morri no level " .. lvl()) end
    end
    diz("BOSS: morri, voltando")
    janelaEm = janelaEm or now
    if janela and now - janelaEm > 3000 then janelaEm = now + 8000 janela.onEnter() end
    return
  end
  janelaEm = nil
  -- voce pegou o char na mao
  if #Pala.teclasDeAndar() > 0 then apertou = apertou or now if now - apertou > 600 then return Pala.bossParar("voce andou com as teclas") end else apertou = nil end
  if CaveBot.isOn() and fase ~= nil and fase ~= "vir" then return Pala.bossParar("voce ligou a hunt") end

  if fase == nil then -- o bot recarregou no meio
    if r.fim then mudar("esperar")
    elseif r.dentro and not isInPz() and not noHub() then
      for _, b in ipairs(LISTA) do if b.nome == r.dentro then alvo = b end end
      luta = { t0 = now, meuMin = hppercent() }
      mudar("lutar")
    else r.dentro = nil mudar("vir") end
  end
  if souMC() and (fase == "vir" or fase == "escolher") then -- o lider parou a rodada: volto para ele
    local L = Pala.naveLider()
    if L and type(L.boss) == "table" and (not L.boss.ativa or L.boss.id ~= r.id or L.boss.pausa) then
      r.semLider = r.semLider or now
      if now - r.semLider > 4000 then acabar("o lider parou") B.fez = nil B.resta = Pala.bossConta() > 0 or nil return end
    else r.semLider = nil end
  end

  if fase == "vir" then
    diz("BOSS: indo para a sala")
    if noHub() and isInPz() then CaveBot.setOff() return mudar("escolher") end
    if Pala.voltando() then return end
    if r.parar and Pala.noTemplo() then return fimDaMinha(r.parar) end
    if not Pala.noTemplo() then
      if CaveBot.isOn() and now - desde > 5000 then B.resta = true return acabar("nao consegui sair da hunt") end -- 5 min em luta: o piloto voltou a cacar
      if not souMC() then return Pala.voltarTemplo("bosses liberados", "boss") end
      if (not isInFight() or isInPz()) and now - falou > 5000 then falou = now say("!templo") end
      return
    end
    if CaveBot.isOn() then CaveBot.setOff() end
    if TargetBot.isOn() then TargetBot.setOff() end
    if g_game.isFollowing and g_game.isFollowing() then g_game.cancelFollow() end
    if not Pala.blessOk() then diz("BOSS: pegando bless") reuniu = now return end -- bless.lua pede ate o servidor confirmar
    -- lider: os MCs so se soltam aqui; espera eles chegarem, no maximo 1 min
    for _, s in ipairs(mcs()) do
      local x = s.boss
      local longe = s.pos and not (s.pz and (s.pos.z == 7 or s.pos.z == 9 and s.pos.x < 130))
      if (longe or type(x) == "table" and x.on and x.id ~= r.id and (tonumber(x.n) or 0) > 0) and now - reuniu < 60000 then diz("BOSS: esperando " .. tostring(s.nome) .. " no templo") return end
    end
    return atravessar(TEMPLO, 3)
  end

  if fase == "escolher" then
    if not noHub() then
      if Pala.noTemplo() then return mudar("vir") end
      if now - desde > 20000 then return mudar("sair") end
      return
    end
    r.dentro, alvo, luta, corpo = nil, nil, nil, nil
    if TargetBot.isOn() then TargetBot.setOff() end
    if r.parar then return fimDaMinha(r.parar) end
    if r.pausa then -- alguem pediu ajuda: seguro aqui; se o pedido sumir, continuo
      if now - (r.pausaEm or 0) < 6000 then diz("BOSS: parado, alguem precisa de ajuda") return end
      r.pausa = nil
    end
    if Pala.recarregando then return end
    local minMana = cfg.voc == "EK" and 25 or cfg.voc == "RP" and 60 or 80
    if (hppercent() < 90 or manapercent() < minMana) and now - desde < 30000 then diz("BOSS: recuperando") return end
    local b, espera = proximo()
    if not b then
      local meu = false -- quem esta na sala que falta e um char meu: ele sai ja, vale esperar mais
      for _, x in ipairs(Pala.naveEstados()) do if type(x.boss) == "table" and x.boss.sala then meu = true end end
      if espera and (hubDesde == nil or now - hubDesde < (meu and 600000 or 180000)) then hubDesde = hubDesde or now diz("BOSS: esperando a porta liberar") return end
      hubDesde = nil
      return fimDaMinha(r.limite or "fiz todos os que eu podia")
    end
    hubDesde, alvo, textoEntrada = nil, b, ""
    return mudar("entrar")
  end

  if fase == "entrar" then
    diz("BOSS: entrando em " .. alvo.nome)
    if not noHub() then
      if Pala.noTemplo() then return mudar("vir") end
      r.dentro, luta, corpo = alvo.nome, { t0 = now, meuMin = 100 }, nil
      B.prox[alvo.nome] = hora() + ESPERA -- as 12 h contam de quando entra
      mudar("lutar")
      TargetBot.setOn()
      saveConfig()
      return anota("entrei em " .. alvo.nome)
    end
    if falta(alvo) > 0 or not serve(alvo) then saveConfig() return mudar("escolher") end
    if outrosEm()[alvo.nome] and perto(pos(), alvo.frente) > 0 then return mudar("escolher") end
    if now - desde > (textoEntrada ~= "" and 6000 or 14000) then
      ocupado[alvo.nome] = { ate = now + 30000, n = (ocupado[alvo.nome] and ocupado[alvo.nome].n or 0) + 1 }
      -- recusa que nao e "tem gente na sala": esperar na porta nao adianta. Deixa para daqui a 12 h e segue
      if recusa(textoEntrada:lower()) then B.trava[alvo.nome] = hora() + 43200 end
      anota("a porta de " .. alvo.nome .. " nao abriu: " .. (textoEntrada ~= "" and textoEntrada or "sem resposta"))
      return mudar("escolher")
    end
    return atravessar(alvo.frente, alvo.dir)
  end

  if fase == "lutar" then
    if noHub() or Pala.noTemplo() then -- fui posto para fora
      if luta.morreu or (luta.hp or 100) <= 3 then r.n = r.n + 1 B.feito[alvo.nome] = (tonumber(B.feito[alvo.nome]) or 0) + 1 anota("sai de " .. alvo.nome .. " logo depois de matar")
      else perdi("sai da sala antes de matar") end
      return mudar(noHub() and "escolher" or "vir")
    end
    if TargetBot.isOff() then TargetBot.setOn() end
    local c
    for _, x in ipairs(getSpectators(false)) do if x:isMonster() and x:getName():lower() == alvo.nome:lower() and x:getHealthPercent() > 0 then c = x end end
    local seg = (now - luta.t0) / 1000
    luta.meuMin = math.min(luta.meuMin or 100, hppercent())
    if c then
      luta.visto, luta.hp, luta.onde = now, c:getHealthPercent(), c:getPosition()
      if luta.ini == nil then luta.ini, luta.iniT = luta.hp, now end
    end
    diz("BOSS: " .. alvo.nome .. (luta.hp and " " .. luta.hp .. "%" or ""))
    if luta.morreu and not c and now - luta.morreu > 400 or luta.visto and not c and now - luta.visto > 6000 and luta.hp <= 15 then
      r.n = (r.n or 0) + 1
      B.feito[alvo.nome] = (tonumber(B.feito[alvo.nome]) or 0) + 1
      B.nao[alvo.nome], r.dentro = nil, nil
      doDia().n = doDia().n + 1
      anota("MATEI " .. alvo.nome .. " em " .. math.floor(seg) .. " s, menor vida " .. luta.meuMin .. "%. " .. tostring(luta.loot or luta.ult or ""))
      Pala.aviso("BOSS MORTO: " .. alvo.nome .. " em " .. math.floor(seg) .. " s!", "ok")
      saveConfig()
      return mudar("loot")
    end
    local fuga = cfg.bossFuga
    if luta.ini and luta.hp < luta.ini and (now - luta.iniT) / (luta.ini - luta.hp) * luta.hp < 9000 then fuga = math.floor(fuga * 0.4) end -- ele cai em menos de 9 s: nao fujo agora
    if hppercent() <= fuga then perdi("minha vida caiu para " .. hppercent() .. "% em " .. math.floor(seg) .. " s") return mudar("sair") end
    if seg > 900 then perdi("15 min e ele nao morreu") return mudar("sair") end
    if not luta.visto and seg > 25 then anota(alvo.nome .. " nao apareceu") r.dentro = nil return mudar("sair") end
    if luta.visto and not c and now - luta.visto > 40000 then anota(alvo.nome .. " sumiu com " .. luta.hp .. "%") r.dentro = nil return mudar("sair") end
    if luta.ini and now - luta.iniT > 60000 then -- vai demorar mais de 10 min: nao da
      local tirei = luta.ini - luta.hp
      if tirei <= 0 or (now - luta.iniT) / tirei * luta.ini > 600000 then perdi("em 1 min so tirei " .. tirei .. "%") return mudar("sair") end
    end
    return
  end

  if fase == "loot" then
    diz("BOSS: pegando o loot de " .. alvo.nome)
    if noHub() or Pala.noTemplo() then return mudar("escolher") end
    if not pegarLoot() then return end
    local l = {}
    r.moedas = (r.moedas or 0) + (corpo and corpo.peguei[49368] or 0)
    B.moedas = (tonumber(B.moedas) or 0) + (corpo and corpo.peguei[49368] or 0)
    doDia().m = doDia().m + (corpo and corpo.peguei[49368] or 0)
    for id, q in pairs(corpo and corpo.peguei or {}) do l[#l + 1] = id .. "x" .. q end
    anota("loot guardado: " .. (#l > 0 and table.concat(l, ", ") or "nada no corpo") .. (corpo and corpo.cheia and " (faltou lugar em todas as BPs)" or ""))
    if corpo and corpo.cheia then Pala.aviso("BOSSES: TODAS as suas BPs estao cheias. Ficou loot no corpo de " .. alvo.nome .. ".", "perigo") end
    for _, c in pairs(getContainers()) do local it = c:getContainerItem() if it and not it:isPickupable() then g_game.close(c) end end -- fecha o corpo
    if corpo and corpo.busca then Pala.bpsFim(corpo.busca) end -- e as BPs que eu abri para procurar lugar
    corpo = nil
    return mudar("sair")
  end

  if fase == "sair" then
    diz("BOSS: saindo da sala")
    if noHub() then return mudar("escolher") end
    if Pala.noTemplo() then return mudar("vir") end
    if TargetBot.isOn() and saida() then TargetBot.setOff() end -- senao ele me puxa de volta para o boss
    return sairDaSala()
  end

  if fase == "esperar" then -- so o lider (ou quem esta sozinho): espera os MCs acabarem e volta para a hunt
    if TargetBot.isOn() then TargetBot.setOff() end
    for _, s in ipairs(mcs()) do
      local x = s.boss
      if type(x) == "table" and x.on and x.id == r.id and not x.fim and hora() - (r.fimEm or hora()) < 2700 then diz("BOSS: esperando " .. tostring(s.nome)) return end
    end
    if r.pausa and now - (r.pausaEm or 0) < 6000 then return end
    local cacava = r.cacava
    acabar(tostring(r.motivo))
    if cacava and cfg.afk then
      cfg.querCacar = true
      Pala.aviso("BOSSES feitos: voltando para a hunt.", "ok")
      if Pala.noTemplo() then Pala.iniciarIda("bosses feitos") else Pala.voltarTemplo("bosses feitos", "cave") end
    end
  end
end)

-- ---------------------------------------------------------------- um char conta para o outro como estao os bosses e a missao: tabela.lua mostra, diaria.lua escolhe a hunt
local ARQT = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/boss_"
function Pala.bossTabela()
  local l = {}
  for _, b in ipairs(LISTA) do
    local x = { n = b.nome }
    local pede = math.max(tonumber(B.pede[b.nome]) or 0, PEDE[b.nome] or 0)
    if pede > lvl() then x.lv = pede
    elseif (tonumber(B.trava[b.nome]) or 0) > hora() then x.tr = B.trava[b.nome]
    else
      if falta(b) > 0 then x.t = B.prox[b.nome] end
      local f = B.nao[b.nome]
      if type(f) == "table" then x.p = f.m if not serve(b) then x.no = true end end
    end
    if Pala.bossando() and dentro() and alvo and alvo.nome == b.nome then x.ag = true end
    l[#l + 1] = x
  end
  local d = doDia()
  return { nome = player:getName(), voc = cfg.voc, lvl = lvl(), hora = hora(), l = l, hj = d.n, mo = d.m, tot = B.moedas, d = Pala.diariaEstado and Pala.diariaEstado() or nil, cham = Pala.bossando() or nil }
end
local gravadoT, gravouT = "", -1e9
macro(3000, function()
  local t = Pala.bossTabela()
  local h = t.hora t.hora = 0
  local ok, s = pcall(json.encode, t)
  if not ok or s == gravadoT and now - gravouT < 60000 then return end
  gravadoT, gravouT, t.hora = s, now, h
  pcall(function() g_resources.writeFileContents(ARQT .. player:getName():gsub("[^%w]", "_") .. ".json", json.encode(t)) end)
end)
local tabOutros, tabOutrosEm = {}, -1e9
function Pala.bossDosOutros(soNave) -- os outros chars deste PC; soNave: so os que me seguem
  if now - tabOutrosEm > 3000 then
    tabOutros, tabOutrosEm = {}, now
    for _, s in ipairs(Pala.meusChars and Pala.meusChars() or {}) do
      local arq = ARQT .. tostring(s.nome):gsub("[^%w]", "_") .. ".json"
      local ok, d = pcall(function() return s.nome ~= player:getName() and g_resources.fileExists(arq) and json.decode(g_resources.readFileContents(arq)) end)
      if ok and type(d) == "table" and type(d.l) == "table" and hora() - (tonumber(d.hora) or 0) < 300 then tabOutros[#tabOutros + 1] = d end
    end
  end
  if not soNave then return tabOutros end
  local l, meu = {}, {}
  for _, s in ipairs(mcs()) do meu[tostring(s.nome)] = true end
  for _, d in ipairs(tabOutros) do if meu[d.nome] then l[#l + 1] = d end end
  return l
end

-- ---------------------------------------------------------------- painel
Pala.titulo("Bosses", true)
Pala.botao("VER BOSSES E MISSAO", function() if Pala.abrirBosses then Pala.abrirBosses() end end)
Pala.switch("diariaOn", "Fazer a missao diaria", "Enquanto a missao diaria de algum char da nave estiver aberta, a hunt e a dela. PvP, socorro e bosses passam na frente")
Pala.switch("bossAuto", "Fazer os bosses sozinho", "Quando os 12 h de espera acabam, a nave se separa no templo, cada char faz os seus bosses do mais fraco ao mais forte, para no primeiro que nao aguentar e todos voltam para a hunt")
Pala.slider("bossFuga", "Sair da sala com %d%% de vida", 0, 80)
local info = Pala.texto("")
Pala.botao("FAZER OS BOSSES AGORA", Pala.bossAgora)
Pala.botao("TENTAR DE NOVO OS QUE EU PERDI", function() B.nao, B.pede, B.trava = {}, {}, {} saveConfig() Pala.aviso("Na proxima rodada tento todos de novo.", "ok") end)
function Pala.bossResumo()
  if Pala.bossando() then return Pala.bossTexto() end
  local n, tot, prox = Pala.bossConta()
  return n > 0 and "BOSSES: " .. n .. " DE " .. tot .. " PRONTOS" or "BOSSES EM " .. (prox and tempo(prox) or "?")
end
macro(1000, function()
  local perdidos = {}
  for _, b in ipairs(LISTA) do if not serve(b) then perdidos[#perdidos + 1] = b.nome .. (B.pede[b.nome] and " (level " .. B.pede[b.nome] .. ")" or "") end end
  local t = Pala.bossResumo() .. (#perdidos > 0 and "\nAinda nao faco: " .. table.concat(perdidos, ", ") or "")
  if info and info.getText and info:getText() ~= t then info:setText(t) end
end)
