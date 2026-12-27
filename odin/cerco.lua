-- CERCO: magic wall em equipe, paralyze em rodizio e golpe forte junto.
-- Todos os clients veem o mesmo mapa ao mesmo tempo, entao cada um faz a mesma conta e fica com os SEUS quadrados:
-- com 3 chars, o 1o cuida dos quadrados 1, 4, 7...; o 2o de 2, 5, 8...; o 3o de 3, 6, 9... Nunca dois no mesmo sqm.
local MW, WG, PARA = 3180, 3156, 3165
local PAREDE = { [10181] = true, [10182] = true } -- como a MW e a WG aparecem no chao
-- intervalo entre as runas: 1 s, medido no servidor. Mais rapido que isso a parede some sem aviso. A folga do ping fica em nucleo.lua
local PARA_MS = 2000 -- o paralyze trava 2 s
if type(cfg.mwCd) ~= "number" or cfg.mwCd4 ~= true then cfg.mwCd, cfg.mwCd4, cfg.mwCd3 = 1000, true, nil end
cfg.mwCd = 1000
local tentadas, nasceram = 0, 0 -- desta sessao, para o quadro da aba PVP
function Pala.mwPlacar() return tentadas, nasceram end

local semMw, semPara, semWg = 0, 0, 0 -- o servidor disse que este char nao pode usar: tenta de novo daqui a 10 min
local jogadas, nJogada, minhas = {}, 0, {} -- paredes que eu joguei agora ha pouco (os outros leem)
local paraEm, paraN, pulso = -1e9, 0, 0
local chuteAviso, chutados = nil, {} -- para onde o EK esta empurrando (os outros leem): esse passo nao foi o alvo que deu
local golpeEm = -1e9 -- meu ultimo golpe
local correndo = false -- o alvo esta andando
local chuteFalhas = 0 -- chutes seguidos que nao sairam

-- MODO "SEM MW": um clique e a nave inteira para de jogar parede e fica so no paralyze e no golpe junto (arquivo nave/modo.json, vale para todos os seus chars)
local ARQ_MODO = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/modo.json"
local modo, modoLido = {}, -1e9
function Pala.semParede()
  if now - modoLido > 400 then
    modoLido = now
    local ok, t = pcall(function() return g_resources.fileExists(ARQ_MODO) and json.decode(g_resources.readFileContents(ARQ_MODO)) or {} end)
    if ok and type(t) == "table" then modo = t end
  end
  return modo.semMw == true
end
function Pala.trocarParede()
  local novo = not Pala.semParede()
  modo.semMw, modoLido = novo, now
  pcall(function() g_resources.writeFileContents(ARQ_MODO, json.encode(modo)) end)
  Pala.arquivo("revide.txt", novo and "MODO: sem MW, so paralyze e combo" or "MODO: MW ligada")
  Pala.aviso(novo and "MW PARADA. A nave toda: so paralyze e combo." or "MW LIGADA de novo.", novo and "perigo" or "ok")
end

-- QUEM COLA NO ALVO: um clique vale para todos os chars deste PC e para as naves dos outros PCs ligados.
-- "todos" cola todo mundo; "rpek" so RP e EK, magos longe; "ek" so o EK. Ninguem escolheu ainda: o de sempre (com EK na nave so ele cola)
local COLA = { todos = "TODOS colados no alvo.", rpek = "RP e EK colados. Magos a distancia.", ek = "So o EK colado. Os outros a distancia." }
function Pala.colaModo() Pala.semParede() return COLA[modo.cola] and modo.cola or nil end
Pala.COLAR = { { "todos", "TODOS", "Todos os chars, de todos os PCs, colam no alvo" }, { "rpek", "RP+EK", "RP e EK colam. Os magos ficam a distancia" }, { "ek", "SO EK", "So o EK cola. Todos os outros ficam a distancia" } }
function Pala.colaVale() -- o que esta valendo agora, tambem quando ninguem escolheu
  local m = Pala.colaModo()
  if m then return m end
  if cfg.voc == "EK" then return "ek" end
  for _, s in ipairs(Pala.naveEstados()) do if s.voc == "EK" then return "ek" end end
  local L = Pala.naveMC() and Pala.naveLider()
  return L and L.voc == "EK" and "ek" or "rpek"
end
local colaVista
local function guardarCola(m, quando)
  Pala.semParede()
  modo.cola, modo.colaEm, modoLido = m, quando, now
  pcall(function() g_resources.writeFileContents(ARQ_MODO, json.encode(modo)) end)
end
function Pala.colaContar(lider) -- conta para os outros PCs; com nome, so para aquele (acabou de ligar)
  Pala.semParede()
  if not COLA[modo.cola] or not tonumber(modo.colaEm) then return end
  local t = modo.cola .. " " .. math.floor(modo.colaEm)
  for _, n in ipairs(lider and { lider } or Pala.socorroLideres()) do Pala.partyMandar("K", t, { para = n, ttl = 20000 }) end
  if not lider and Pala.redeLigada() then Pala.partyMandar("K", t, { urgente = true, ttl = 20000 }) end
end
function Pala.colarModo(m)
  if not COLA[m] then return end
  Pala.semParede()
  guardarCola(m, math.max(os.time(), (tonumber(modo.colaEm) or 0) + 1))
  Pala.colaContar()
end
function Pala.colaOuvir(nome, s) -- outro PC trocou: vale o clique mais novo
  local m, t = tostring(s):match("^(%a+) (%d+)$")
  t = tonumber(t)
  if not COLA[m] or not t or t > os.time() + 600 or Pala.meuChar(nome) or not (Pala.ehAmigo(nome) or Pala.redeTem(nome)) then return end
  Pala.semParede()
  if t > (tonumber(modo.colaEm) or 0) then guardarCola(m, t) end
end
macro(300, function()
  local m = Pala.colaModo()
  local k = m and m .. tostring(modo.colaEm)
  if k == colaVista then return end
  local primeira = colaVista == nil and now < 20000
  colaVista = k
  if not m then return end
  if cfg.pvpKite then cfg.pvpKite = false Pala.refresh("pvpKite") end -- "Manter distancia" da aba PVP brigaria com esta escolha
  if not primeira then Pala.aviso(COLA[m], "ok") Pala.arquivo("revide.txt", "COLAR: " .. COLA[m]) end
end)
-- este char cola no alvo? temEk: tem um EK da nave na tela
function Pala.devoColar(temEk)
  if cfg.voc == "EK" then return true end
  local m = Pala.colaModo()
  if m == "todos" then return true end
  if m == "ek" then return false end
  return cfg.voc == "RP" and (m == "rpek" or not temEk)
end

local function runas()
  local sem = Pala.semParede()
  return { mw = not sem and semMw < now and itemAmount(MW) or 0, wg = not sem and cfg.cercoWg and cfg.voc == "ED" and semWg < now and itemAmount(WG) or 0,
    pr = (cfg.paraEquipe or sem) and itemAmount(PARA) > 0 or nil, -- tem a runa: a vaga de ataque fica com ele
    pa = (cfg.paraEquipe or sem) and semPara < now and itemAmount(PARA) or 0 }
end
function Pala.cercoEstado() -- vai no arquivo do char
  return { r = runas(), j = jogadas, p = paraN, b = pulso, cf = chuteFalhas, ch = chuteAviso }
end

-- ---------------------------------------------------------------- alvo e quem participa
local function alvoCerco()
  if isInPz() or Pala.foraDaBriga() then return end
  if Pala.revidando() then
    local c = getPlayerByName(Pala.focoPk())
    return c and (Pala.comCaveira(c) or Pala.podeSemCaveira(c:getName())) and c or nil
  end
  -- player marcado na mao: vale o alvo e a opcao do LIDER, mesmo para o MC que esta sem vaga para bater
  local dele, L = Pala.alvoDoLider()
  if dele and L.cz then return dele end
  if not cfg.cercoPvp then return end
  local t = Pala.alvo()
  return t and t:isPlayer() and not Pala.aliado(t) and t or nil
end

local vistos = {} -- nome -> o que ja vi dos outros, com a hora DESTE client
local function outros()
  local l = {}
  local nomes = {}
  local L = Pala.naveMC() and Pala.naveLider()
  if L then table.insert(nomes, L) end
  for _, s in ipairs(Pala.naveEstados()) do table.insert(nomes, s) end
  for _, s in ipairs(Pala.amigosLista()) do table.insert(nomes, s) end -- amigos de outro PC na mesma party
  for _, s in ipairs(nomes) do
    if s.nome ~= player:getName() and type(s.cerco) == "table" then
      local v = vistos[s.nome] or { j = {}, p = s.cerco.p, b = s.cerco.b, pEm = -1e9, bEm = -1e9 }
      vistos[s.nome] = v
      for _, q in ipairs(s.cerco.j or {}) do if not v.j[q.n] then v.j[q.n] = { t = now, q = q } end end
      for n, x in pairs(v.j) do if now - x.t > 3000 then local tem = false for _, q in ipairs(s.cerco.j or {}) do tem = tem or q.n == n end if not tem then v.j[n] = nil end end end
      local ch = s.cerco.ch
      if ch and v.ch ~= ch.n then v.ch = ch.n table.insert(chutados, { x = ch.x, y = ch.y, t = now }) end
      if v.p ~= s.cerco.p then v.p, v.pEm = s.cerco.p, now end
      if v.b ~= s.cerco.b then v.b, v.bEm = s.cerco.b, now end
      table.insert(l, s)
    end
  end
  return l
end

local function ordem(lista, alvo) -- quem tem parede e esta perto: druid por ultimo, porque ele para para o paralyze
  local l = {}
  local function por(nome, voc, r, p)
    if (r.mw or 0) + (r.wg or 0) > 0 and p and p.z == alvo.z and getDistanceBetween(p, alvo) <= 8 then
      table.insert(l, { nome = nome, k = (voc == "ED" and "2" or "1") .. nome })
    end
  end
  por(player:getName(), cfg.voc, runas(), pos())
  for _, s in ipairs(lista) do
    local c = getPlayerByName(s.nome)
    por(s.nome, s.voc, s.cerco.r or {}, c and c:getPosition() or s.pos)
  end
  table.sort(l, function(a, b) return a.k < b.k end)
  for i, x in ipairs(l) do if x.nome == player:getName() then return i, #l end end
  return nil, #l
end

-- ---------------------------------------------------------------- como ele esta andando
local rastro = { id = nil }
local chutado = nil -- meu ultimo empurrao
local function foiEmpurrado(p)
  for i = #chutados, 1, -1 do
    local q = chutados[i]
    if now - q.t > 1500 then table.remove(chutados, i) elseif q.x == p.x and q.y == p.y then return true end
  end
  return false
end
local function seguirRastro(c)
  local p = c:getPosition()
  if rastro.id ~= c:getId() then rastro = { id = c:getId(), passos = {}, p = p, t = now, desde = now, vmax = 0 } end
  if p.x ~= rastro.p.x or p.y ~= rastro.p.y or p.z ~= rastro.p.z then
    local dx, dy = p.x - rastro.p.x, p.y - rastro.p.y
    local foiChute = foiEmpurrado(p)
    if foiChute or p.z ~= rastro.p.z or math.max(math.abs(dx), math.abs(dy)) > 2 then rastro.passos = {}
    else
      table.insert(rastro.passos, { x = dx, y = dy, dt = now - rastro.t })
      if #rastro.passos > 4 then table.remove(rastro.passos, 1) end
    end
    rastro.p, rastro.t = p, foiChute and rastro.t or now
  end
  local ok, v = pcall(function() return c:getSpeed() end)
  if ok and type(v) == "number" and v > 0 then rastro.v = v rastro.vmax = math.max(rastro.vmax, v) end
  return p
end
local function lento() return rastro.v ~= nil and rastro.vmax > 0 and rastro.v < rastro.vmax * 0.7 end

-- para onde ele foge, a quantos sqm por a parede e se esta mesmo fugindo
local function fuga(c, p, lista)
  local cx, cy, n = posx(), posy(), 1
  for _, s in ipairs(lista) do
    local q = getPlayerByName(s.nome)
    q = q and q:getPosition()
    if q and q.z == p.z and getDistanceBetween(q, p) <= 8 then cx, cy, n = cx + q.x, cy + q.y, n + 1 end
  end
  cx, cy = cx / n, cy / n
  local longeX, longeY = p.x - cx, p.y - cy -- sentido contrario ao da nave
  local ritmo = #rastro.passos > 0 and rastro.passos[#rastro.passos].dt or 0
  local andando = #rastro.passos > 0 and now - rastro.t < math.max(450, math.min(800, ritmo * 3)) -- travadinha do ping nao conta como parado
  if andando then
    local x, y, dt, m = 0, 0, 0, 0
    for i = math.max(1, #rastro.passos - 1), #rastro.passos do -- os 2 ultimos passos: virou, a parede vira junto
      local s = rastro.passos[i]
      x, y = x + s.x, y + s.y
      if s.dt < 1200 then dt, m = dt + s.dt, m + 1 end
    end
    if x == 0 and y == 0 then local s = rastro.passos[#rastro.passos] x, y = s.x, s.y end
    if x ~= 0 or y ~= 0 then
      do -- andou, leva MW na frente, para qualquer lado que for
        local passo = m > 0 and dt / m or 300
        return x, y, math.max(2, math.min(4, math.floor((Pala.eco + 60) / math.max(60, passo)) + 2)), true -- a parede so nasce depois da resposta do servidor: tem que ser onde ele ainda nao chegou
      end
    end
  end
  if math.abs(longeX) + math.abs(longeY) < 0.3 then -- estamos em volta dele: vale para onde ele olha
    local d = ({ [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } })[c:getDirection()] or { 0, 1 }
    longeX, longeY = d[1], d[2]
  end
  return longeX, longeY, 1, false
end

-- quadrados do anel, do mais "na frente da fuga" para os lados. Parede de pedra ja fecha sozinha e sai da lista
local function temParede(tile)
  for _, i in ipairs(tile:getItems()) do if PAREDE[i:getId()] then return true end end
  return false
end
local function daNaveEm(q, lista)
  if posx() == q.x and posy() == q.y then return true end
  for _, s in ipairs(lista) do
    local c = getPlayerByName(s.nome)
    local o = c and c:getPosition()
    if o and o.x == q.x and o.y == q.y and o.z == q.z then return true end
  end
  return false
end
local function anel(p, ex, ey, raio)
  local l, tam = {}, math.sqrt(ex * ex + ey * ey)
  for x = -raio, raio do
    for y = -raio, raio do
      if math.max(math.abs(x), math.abs(y)) == raio then
        local cos = (x * ex + y * ey) / (tam * math.sqrt(x * x + y * y))
        do
          local q = { x = p.x + x, y = p.y + y, z = p.z }
          local tile = g_map.getTile(q)
          if tile and (tile:isWalkable(true) or temParede(tile)) then
            table.insert(l, { q = q, tile = tile, cos = cos, ang = math.floor((1 - cos) * 100 + 0.5), lado = x * ey - y * ex })
          end
        end
      end
    end
  end
  table.sort(l, function(a, b)
    if a.ang ~= b.ang then return a.ang < b.ang end
    if a.lado ~= b.lado then return a.lado < b.lado end
    if a.q.x ~= b.q.x then return a.q.x < b.q.x end
    return a.q.y < b.q.y
  end)
  return l
end
Pala.cercoAnel = anel

local function reservado(q) -- outro char acabou de jogar aqui
  for _, v in pairs(vistos) do
    for _, x in pairs(v.j) do if now - x.t < 2500 and x.q.x == q.x and x.q.y == q.y and x.q.z == q.z then return true end end
  end
  for _, m in ipairs(minhas) do if now - m.t < 1500 and m.x == q.x and m.y == q.y and m.z == q.z then return true end end
  return false
end
local ruim = {}
local function livre(s)
  if temParede(s.tile) or reservado(s.q) or s.tile:hasCreature() then return false end
  local f = ruim[s.q.x .. "," .. s.q.y]
  if f and f.n >= 2 and now - f.t < 15000 then return false end -- aqui a parede nao nasce: nao insiste
  return getDistanceBetween(pos(), s.q) <= 7 and s.tile:canShoot() and s.tile:getTopUseThing() ~= nil
end

-- ---------------------------------------------------------------- jogar
local ultima -- ultima runa, para entender a resposta do servidor
local function jogarParede(s)
  local r = runas()
  local id = r.mw > 0 and MW or r.wg > 0 and WG
  if not id then return false end
  nJogada = nJogada + 1
  local q = { n = nJogada, x = s.q.x, y = s.q.y, z = s.q.z }
  table.insert(jogadas, q)
  if #jogadas > 4 then table.remove(jogadas, 1) end
  table.insert(minhas, { x = q.x, y = q.y, z = q.z, t = now })
  if #minhas > 8 then table.remove(minhas, 1) end
  useWith(id, s.tile:getTopUseThing())
  Pala.grupoUsou(1, cfg.mwCd)
  ultima = { id = id, t = now, tile = s.tile }
  if Pala.navePublicar then Pala.navePublicar() end -- avisa os outros na hora
  local meu, andava = ultima, correndo
  tentadas = tentadas + 1
  local onde = "" -- onde ele estava quando a parede devia nascer
  schedule(100, function() local a = alvoCerco() local o = a and a:getPosition() if o then onde = " alvo em " .. o.x .. "," .. o.y end end)
  schedule(1000, function()
    local tile = g_map.getTile(s.q)
    local chave = q.x .. "," .. q.y
    if tile and temParede(tile) then nasceram, ruim[chave] = nasceram + 1, nil Pala.folgaRuna(true)
    elseif meu.recusada then onde = " RECUSADA" .. onde Pala.folgaRuna(false)
    elseif not andava then ruim[chave] = { n = (ruim[chave] and now - ruim[chave].t < 15000 and ruim[chave].n or 0) + 1, t = now } end
    if tile and not temParede(tile) and not meu.recusada and not tile:hasCreature() and not (meu.resposta or ""):find("room") and not (meu.resposta or ""):find("throw") then Pala.folgaRuna(false) end -- sumiu sem motivo
    Pala.arquivo("revide.txt", (id == MW and "MW" or "WG") .. " em " .. q.x .. "," .. q.y .. (andava and " na frente" or "") .. (tile and temParede(tile) and " ok" or " NAO saiu" .. onde) .. (meu.resposta and " [" .. meu.resposta .. "]" or "") .. " eco " .. math.floor(Pala.eco))
  end)
  return true
end

local quer, querDesde = nil, 0
local cerco = { id = nil }
local segura, recusaDesde = -1, nil
-- o alvo esta correndo, ou falta fechar a volta: os mages ficam em SD e parede (1 s cada). Magia travaria a parede por 2 s
function Pala.cercoLigado() return cfg.cerco and cerco.id ~= nil and (correndo or cerco.falta) and not Pala.semParede() and runas().mw > 0 end
function Pala.cercoQuer(alvo) -- o ataque deixa a vez para a parede
  if alvo:isPlayer() and alvo:getHealthPercent() <= cfg.pvpFinalHp then return false end -- quase morto: so bate
  if quer ~= nil and now - querDesde < 400 or now < segura then return true end
  if not cfg.cerco or not alvo:isPlayer() or cerco.id == alvo:getId() then return false end
  if cfg.pvpChutar then return false end
  local c, r = alvoCerco(), runas() -- alvo novo: a primeira jogada e a parede
  return c == alvo and r.mw + r.wg > 0
end
macro(50, function()
  quer = nil
  if not cfg.cerco and not cfg.paraEquipe and not Pala.semParede() then return end
  local c = alvoCerco()
  if not c or c:getHealthPercent() <= 0 then cerco = { id = nil } return end
  local p = seguirRastro(c)
  if cerco.id ~= c:getId() then cerco = { id = c:getId(), n = 0, t = -1e9, desde = now } end
  if p.z ~= posz() or getDistanceBetween(pos(), p) > 9 then return end
  if hppercent() <= cfg.hpCritico then return end -- primeiro nao morrer
  local lista = outros()
  local ex, ey, raio, fugindo = fuga(c, p, lista)
  correndo = fugindo

  -- 1) paralyze: logo na abertura e sempre que ele voltar a ficar rapido. Um de cada vez
  if (cfg.paraEquipe or Pala.semParede()) and Pala.souAtacante() and runas().pa > 0 and not lento() and getDistanceBetween(pos(), p) <= 7 then
    -- ele se cura e volta a correr: fugindo, joga de novo assim que a recarga deixa
    local folga = (cfg.pvpChutar or fugindo or getDistanceBetween(pos(), p) >= 3) and 1100 or 2500
    local vez = now - paraEm > folga and now - (Pala.vagaNegada or -1e9) > 3000 -- sem vaga o paralyze tambem e recusado, e gastava 2 s de cada vez. O ataque, que nao custa nada, testa antes
    for _, v in pairs(vistos) do if now - v.pEm < folga - 300 then vez = false end end
    for _, s in ipairs(lista) do -- dois com a runa: na abertura joga o primeiro da lista
      if s.cerco.r and (s.cerco.r.pa or 0) > 0 and s.nome < player:getName() and now - cerco.desde < 2000 then vez = false end
    end
    if vez then
      quer, querDesde = "para", now
      if Pala.runaPronta() then
        paraEm, paraN = now, paraN + 1
        useWith(PARA, c)
        Pala.grupoUsou(1, PARA_MS)
        ultima = { id = PARA, t = now }
        if Pala.navePublicar then Pala.navePublicar() end
        Pala.arquivo("revide.txt", "paralyze em " .. c:getName())
      end
      return
    end
  end

  -- 2) paredes
  -- cada um na sua funcao: alvo parado, quem esta sem vaga de ataque fecha a jaula sem parar; quem tem vaga fica no chute, no paralyze e no golpe. Parede deles so tiraria os quadrados do chute
  -- e barraria o tiro dos mages. MW entra quando ele corre, quando o EK nao esta colado ou quando o chute nao sai 3 vezes seguidas.
  if cfg.pvpChutar and not fugindo and Pala.souAtacante() then
    local function chutando(voc, onde, falhas) return voc == "EK" and onde and onde.z == p.z and getDistanceBetween(onde, p) <= 2 and (falhas or 0) < 3 end
    if chutando(cfg.voc, pos(), chuteFalhas) then cerco.falta = nil return end
    for _, s in ipairs(lista) do
      local o = getPlayerByName(s.nome)
      if chutando(s.voc, o and o:getPosition(), s.cerco.cf) then cerco.falta = nil return end
    end
  end
  if not cfg.cerco or c:getHealthPercent() > cfg.cercoHp then return end
  local k, n = ordem(lista, p)
  -- fechando a jaula: as magias esperam a volta completar (no maximo 4 s a cada 15 s). Preso, ele apanha 20 s sem sair
  local function guardar()
    if not cerco.guarda or now - cerco.guarda > 15000 then cerco.guarda = now end
    if now - cerco.guarda < 4000 then quer, querDesde = "mw", now end
  end
  if k and not fugindo and (cerco.falta or cerco.n == 0) then guardar() end
  -- andando a MW vem primeiro. Quem esta sem vaga de ataque joga uma por segundo; quem bate alterna: uma MW, um golpe
  local alterna = fugindo and k and golpeEm < cerco.t and now - cerco.t < 2600 and Pala.souAtacante() and g_game.getAttackingCreature() == c
  if not k or now - cerco.t < cfg.mwCd - 150 then return end -- 200 ms antes ja reserva a vez, senao a magia de ataque entra na frente
  local S = anel(p, ex, ey, raio)
  -- MW tambem barra runa e passagem: o quadrado entre ele e quem da nave ainda nao colou fica aberto
  local passagem = {}
  local function deixa(q)
    if q and q.z == p.z and getDistanceBetween(q, p) > 1 and getDistanceBetween(q, p) <= 8 then
      local d = getDistanceBetween(q, p)
      passagem[math.floor((q.x - p.x) / d + 0.5) .. "," .. math.floor((q.y - p.y) / d + 0.5)] = true
    end
  end
  deixa(pos())
  for _, s in ipairs(lista) do local c2 = getPlayerByName(s.nome) deixa(c2 and c2:getPosition()) end

  local limite
  if not fugindo and now - rastro.t < 150 then return end -- acabou de aparecer ou de andar: parede colada agora nasceria atras dele e barraria a nave
  if not fugindo then limite = -2 -- JAULA: parado ou brigando. Fecha a volta inteira, so sobram os quadrados dos nossos chars
  else
    -- CORRENDO: joga se fecha a passagem inteira (corredor, porta, canto). Em campo aberto ele contorna, entao vale mais bater
    local abertos = 0
    for _, s in ipairs(raio >= 2 and S or anel(p, ex, ey, 2)) do
      if s.cos > 0.4 and not temParede(s.tile) then abertos = abertos + 1 end
    end
    if abertos == 0 or alterna and abertos > n then return end -- da para fechar a passagem inteira: todos jogam, sem alternar
    limite = 0.4
  end
  local function serve(s)
    if s.cos < limite or not livre(s) or daNaveEm(s.q, lista) then return false end
    return raio > 1 or not passagem[(s.q.x - p.x) .. "," .. (s.q.y - p.y)]
  end
  local escolha, sobras = nil, {}
  for i, s in ipairs(S) do
    if serve(s) then
      if (i - k) % n == 0 then escolha = s break end
      table.insert(sobras, s)
    end
  end
  cerco.falta = escolha ~= nil or #sobras > 0
  -- os meus ja estao fechados e sobrou buraco de outro: espero a minha vez, para nao cair no mesmo quadrado
  if escolha or #sobras == 0 then cerco.sobra = nil
  else
    cerco.sobra = cerco.sobra or now
    if now - cerco.sobra >= 100 + k * 100 then escolha = sobras[(k - 1) % #sobras + 1] else quer, querDesde = "mw", now return end
  end
  if escolha then
    quer, querDesde = "mw", now
    if Pala.runaPronta() and jogarParede(escolha) then cerco.t, cerco.n, cerco.sobra = now, cerco.n + 1, nil end
  end
end)

-- ---------------------------------------------------------------- chutar
-- Alvo parado (canto, atras de bicho): o EK empurra ele para o quadrado mais aberto e mais perto da nave.
-- Fora do lugar ele perde a protecao do canto, e o paralyze do druid pega ele tentando voltar.
if cfg.pvpChutar == nil then cfg.pvpChutar = true end
if type(cfg.chuteMs) ~= "number" or not cfg.chuteV2 then cfg.chuteMs, cfg.chuteV2 = 50, true end
local chuteEm, chutes, chuteRuim = -1e9, 0, {}
-- o servidor nao deixa empurrar ninguem para cima de fogo, veneno ou energia: apaga com destroy field e chuta em seguida
local DESTROY = 3148
local limpou = {}
local destRuim, destPausa, destMsg = 0, -1e9, nil -- fogo que nao apaga: 2 seguidos e para de gastar a vez do golpe com isso
onTextMessage(function(_, t) if destMsg and now - destMsg.t < 340 and #destMsg.l < 90 and not t:find("hitpoints") and not t:find("mana") and not t:find("oot") then destMsg.l = destMsg.l .. (now - destMsg.t) .. "ms " .. t:sub(1, 40) .. " | " end end)
local function podeDestroy() return now >= destPausa and itemAmount(DESTROY) > 0 end
local function temCampo(tile) return tile:isWalkable(true) and not tile:isPathable() end
local function souChutador(lista) -- o EK; sem EK na nave, o primeiro da lista que estiver colado
  if cfg.voc == "EK" then return true end
  for _, s in ipairs(lista) do if s.voc == "EK" or s.nome < player:getName() then return false end end
  return true
end
local tirei, tirados = -1e9, 0
-- medido no Primot: o servidor resolve cada empurrao em uns 260 ms mais a latencia. Resposta em menos de 200 ms = ele tentou mover
-- um item que esta embaixo do player. O proximo pedido sai no instante em que esse termina, dando certo ou nao
local vez = nil -- empurrao em andamento: { de, q, t = primeiro pedido, e = ultimo pedido, falha = resposta do servidor }
onTextMessage(function(_, t)
  if not vez then return end
  if #vez.l < 120 and not t:find("hitpoints") and not t:find("mana") and not t:find("Using") and not t:find("oot") then vez.l = vez.l .. (now - vez.t) .. "ms " .. t:sub(1, 40) .. " | " end
  local d = now - vez.e
  if d < 30 then return end
  if t:find("Sorry, not possible") then
    if d >= 200 then vez.falha = "cheio" elseif now - (Pala.pocaoEm or -1e9) > 200 then vez.falha = "item" end -- potion recusada da a mesma mensagem
  elseif d >= 200 and t:find("not enough room") then vez.falha = "cheio" end
end)
local function chuteFim(ok)
  if ok then chuteFalhas = 0 else
    chuteRuim[vez.q.x .. "," .. vez.q.y] = now
    chuteFalhas = chuteFalhas + 1
    schedule(15000, function() chuteFalhas = math.max(0, chuteFalhas - 1) end)
  end
  if chutes <= 25 then Pala.arquivo("revide.txt", "chute para " .. vez.q.x .. "," .. vez.q.y .. (ok and " ok em " or " nao foi em ") .. now - vez.t .. "ms" .. (vez.n > 1 and " (" .. vez.n .. " pedidos)" or "") .. (not ok and vez.l ~= "" and " [" .. vez.l .. "]" or "")) end
  vez = nil
end
-- corpo ou item no chao embaixo dele: o servidor moveria o item no lugar do player ("Sorry, not possible"). Puxa para o meu pe
local naoSai = {}
local function tirarItem(p)
  local tile = g_map.getTile(p)
  local ok, topo = pcall(function() return tile:getTopMoveThing() end)
  if not ok or not topo or topo:isCreature() then return false end
  local fixo = false
  pcall(function() fixo = topo:isNotMoveable() end)
  local chave = p.x .. "," .. p.y .. "," .. topo:getId()
  if fixo or now - tirei < 150 or (naoSai[chave] or 0) >= 2 then return false end -- pedi 2 vezes e continua la: e enfeite do chao
  naoSai[chave] = (naoSai[chave] or 0) + 1
  tirei, tirados = now, tirados + 1
  if tirados <= 6 then Pala.arquivo("revide.txt", "tirei o item " .. topo:getId() .. " de baixo dele") end
  g_game.move(topo, pos(), topo:getCount())
  return true
end
local function melhorQuadrado(p, lista)
  local aberto = function(q) local t = g_map.getTile(q) return t and t:isWalkable(true) and not temParede(t) end
  local melhor, nota
  for x = -1, 1 do for y = -1, 1 do
    local q = { x = p.x + x, y = p.y + y, z = p.z }
    local tile = (x ~= 0 or y ~= 0) and g_map.getTile(q)
    if tile and tile:isWalkable() and not tile:hasCreature() and not temParede(tile) and not Pala.corEscada(q) and now - (chuteRuim[q.x .. "," .. q.y] or -1e9) > 4000 then
      local n = 0
      for a = -1, 1 do for b = -1, 1 do if (a ~= 0 or b ~= 0) and aberto({ x = q.x + a, y = q.y + b, z = q.z }) then n = n + 1 end end end
      local d = getDistanceBetween(pos(), q)
      for _, s in ipairs(lista) do local o = getPlayerByName(s.nome) if o and o:getPosition() then d = d + getDistanceBetween(o:getPosition(), q) end end
      -- quadrado que continua colado em mim: emenda um chute no outro sem precisar andar
      -- diagonal primeiro: o passo na diagonal demora 3x mais, e paralisado ele quase nao volta. Com fogo so se nao sobrar outro: apagar atrasa
      local v = n - d * 0.8 + (x ~= 0 and y ~= 0 and 20 or 0) + (getDistanceBetween(pos(), q) <= 1 and 8 or 0) - (temCampo(tile) and (podeDestroy() and 24 or 60) or 0)
      if not nota or v > nota then melhor, nota = q, v end
    end
  end end
  return melhor
end
local function empurrar(c, p)
  chuteEm, vez.e, vez.n, vez.falha = now, now, vez.n + 1, nil
  chutado = { x = vez.q.x, y = vez.q.y, t = now }
  table.insert(chutados, chutado)
  if vez.n == 1 then
    chuteAviso = { x = vez.q.x, y = vez.q.y, n = (chuteAviso and chuteAviso.n or 0) + 1 }
    if Pala.navePublicar then Pala.navePublicar() end
  end
  if hppercent() > 55 then Pala.semPocao = now + 300 end -- nada no meio do pedido. Com menos vida que isso, a cura vem primeiro
  Pala.moverBot(c, vez.q, 1)
end
macro(50, function()
  if not cfg.pvpChutar then vez = nil return end
  local c = alvoCerco()
  if not c or c:getHealthPercent() <= 0 or rastro.id ~= c:getId() then chutes, vez, chuteFalhas, tirados = 0, nil, 0, 0 return end
  local p = c:getPosition()
  if vez then
    if p.x == vez.q.x and p.y == vez.q.y then chuteFim(true) -- caiu no quadrado: o proximo ja sai agora
    elseif p.x ~= vez.de.x or p.y ~= vez.de.y then vez = nil -- ele andou sozinho
    elseif vez.falha == "item" then
      if tirarItem(p) and vez.n < 4 then vez.falha, vez.reenvia = nil, now + 80 else chuteFim(false) end -- sem item para tirar: troca de quadrado na hora
    elseif vez.falha == "cheio" then chuteFim(false)
    elseif now - vez.t > 1100 then chuteFim(false) end
  end
  if getDistanceBetween(pos(), p) > 1 then return end
  if vez then
    if vez.reenvia then
      if now >= vez.reenvia then vez.reenvia = nil empurrar(c, p) end
    elseif now - vez.e > 380 + math.min(200, Pala.eco) then empurrar(c, p) end -- sem resposta: pede de novo
    return
  end
  if now - rastro.t < 300 and not (chutado and chutado.x == p.x and chutado.y == p.y) then return end -- ainda esta andando
  if now - chuteEm < cfg.chuteMs then return end
  local lista = outros()
  if not souChutador(lista) then return end
  local q = melhorQuadrado(p, lista)
  if not q then return end
  local tile, chave = g_map.getTile(q), q.x .. "," .. q.y
  if tile and temCampo(tile) and not podeDestroy() then return end -- so sobrou quadrado com fogo: ninguem e empurrado para cima dele
  if tile and temCampo(tile) then
    if now - (limpou[chave] or -1e9) < 450 then return end -- o fogo leva um instante para sumir
    if limpou[chave] and now - limpou[chave] < 1500 then chuteRuim[chave] = now return end -- jogou e nao apagou: outro quadrado
    segura = now + 250 -- magia agora faria o servidor recusar a runa
    if Pala.recarga(1) < 1 then return end
    limpou[chave] = now
    useWith(DESTROY, tile:getTopUseThing())
    Pala.travaRuna(1000)
    destMsg = { t = now, l = "" }
    local msg = destMsg
    schedule(350, function()
      local t = g_map.getTile(q)
      local falhou = t and temCampo(t)
      if falhou then
        destRuim = destRuim + 1
        if destRuim >= 2 then destPausa, destRuim = now + 6000, 0 end
      else destRuim = 0 end
      if chutes <= 25 then Pala.arquivo("revide.txt", "destroy field em " .. chave .. (falhou and " NAO apagou [" .. msg.l .. "]" or " ok")) end
    end)
    return
  end
  chutes = chutes + 1
  vez = { de = { x = p.x, y = p.y }, q = q, t = now, e = now, n = 0, l = "" }
  if tirarItem(p) then vez.reenvia = now + 80 return end
  empurrar(c, p)
end)

-- quando VOCE empurra um player com o mouse, anota como foi e o que o servidor respondeu (para o bot copiar)
do
  local G2 = modules.corelib
  G2.odinMoveOriginal = G2.odinMoveOriginal or g_game.move
  local original, meu = G2.odinMoveOriginal, false
  local obs = nil
  onTextMessage(function(_, t) if obs and #obs.l < 160 and now - obs.t < 1500 and not t:find("hitpoints") and not t:find("oot") then obs.l = obs.l .. (now - obs.t) .. "ms " .. t:sub(1, 45) .. " | " end end)
  Pala.moverBot = function(...) meu = true local r = g_game.move(...) meu = false return r end
  g_game.move = function(t, q, n, ...)
    if not meu then pcall(function()
      if not t:isCreature() or not t:isPlayer() or t:isLocalPlayer() then return end
      local p, det = t:getPosition(), ""
      for _, th in ipairs(g_map.getTile(p):getThings()) do det = det .. (th:isCreature() and "C" or tostring(th:getId())) .. " " end
      local o = { t = now, l = "" }
      obs = o
      local txt = "VOCE empurrou " .. t:getName() .. " de " .. p.x .. "," .. p.y .. " para " .. q.x .. "," .. q.y .. ", eu em " .. posx() .. "," .. posy() .. ", chao " .. det
      for i = 1, 30 do schedule(i * 50, function()
        local a = t:getPosition()
        if not o.fim and a and (a.x ~= p.x or a.y ~= p.y) then o.fim = true Pala.arquivo("revide.txt", txt .. ": foi para " .. a.x .. "," .. a.y .. " em " .. now - o.t .. "ms " .. o.l)
        elseif i == 30 and not o.fim then Pala.arquivo("revide.txt", txt .. ": nao foi " .. o.l) end
      end) end
    end) end
    return original(t, q, n, ...)
  end
end

local ouvindo = nil
onTextMessage(function(m, t) if ouvindo and #ouvindo.l < 300 then ouvindo.l = ouvindo.l .. (now - ouvindo.t) .. "ms(" .. tostring(m) .. ") " .. t:sub(1, 70) .. " | " end end)
-- teste pedido de fora: o lider empurra um char SEU que esteja colado e mede quanto o servidor demora em cada situacao
function Pala.testarChute()
  local CASOS = { "um pedido", "um pedido", "pede de novo aos 500ms", "potion aos 400ms", "potion e pedido juntos", "um pedido" }
  local i = 0
  local function log(t) Pala.arquivo("revide.txt", "teste de chute: " .. t) end
  local function proximo()
    i = i + 1
    if not CASOS[i] then return log("fim") end
    local c
    for _, x in ipairs(getSpectators(false)) do if x:isPlayer() and not x:isLocalPlayer() and Pala.meuChar(x:getName()) and getDistanceBetween(pos(), x:getPosition()) <= 1 then c = x break end end
    if not c then log(CASOS[i] .. ": nenhum char meu colado") return schedule(1500, proximo) end
    local p, q = c:getPosition(), nil
    for x = -1, 1 do for y = -1, 1 do
      local t = { x = p.x + x, y = p.y + y, z = p.z }
      local tile = (x ~= 0 or y ~= 0) and g_map.getTile(t)
      if tile and tile:isWalkable() and tile:isPathable() and not tile:hasCreature() and getDistanceBetween(pos(), t) <= 1 then q = q or t end
    end end
    if not q then log(CASOS[i] .. ": sem quadrado livre") return schedule(1500, proximo) end
    local t0, caso, visto = now, CASOS[i], false
    local topo = g_map.getTile(p):getTopMoveThing()
    ouvindo = { t = now, l = "" }
    local det = c:getName() .. " de " .. p.x .. "," .. p.y .. " para " .. q.x .. "," .. q.y .. " eu " .. posx() .. "," .. posy()
    pcall(function()
      det = det .. " pilha " .. tostring(c:getStackPos()) .. " passavel " .. tostring(c:isPassable()) .. " coisas "
      for _, th in ipairs(g_map.getTile(p):getThings()) do det = det .. (th:isCreature() and "C" or tostring(th:getId())) .. " " end
    end)
    log(caso .. ": " .. det)
    if caso == "potion e pedido juntos" then Pala.usarItem(Pala.potionAtual(false)) end
    Pala.moverBot(c, q, 1)
    if caso == "pede de novo aos 500ms" then schedule(500, function() Pala.moverBot(c, q, 1) end) end
    if caso == "potion aos 400ms" then schedule(400, function() Pala.usarItem(Pala.potionAtual(false)) end) end
    for k = 1, 60 do schedule(k * 50, function()
      local o = c:getPosition()
      if not visto and o and (o.x ~= p.x or o.y ~= p.y) then visto = true log(caso .. ": saiu em " .. now - t0 .. "ms" .. (o.x == q.x and o.y == q.y and "" or " (andou sozinho)")) end
      if k == 60 and not visto then log(caso .. ": NAO saiu em 3 s" .. (topo and not topo:isCreature() and " (tem item embaixo)" or "")) end
      if k == 60 and ouvindo.l ~= "" then log("servidor: " .. ouvindo.l) end
    end) end
    schedule(3800, proximo)
  end
  log("comecou" .. (isInPz() and " na PZ" or ""))
  proximo()
end

-- ---------------------------------------------------------------- golpe junto
-- Os golpes tem recarga de 1 ou 2s, entao basta acertar o passo UMA vez: quem vem depois na lista espera o golpe
-- do primeiro (menos de 1s, no maximo a cada 10s) e dai em diante todos batem no mesmo instante.
function Pala.comboFoi() pulso, golpeEm = pulso + 1, now if Pala.navePublicar and alvoCerco() then Pala.navePublicar() end end
local acertar, acertoEm, acertoId = nil, -1e9, nil
function Pala.comboEspera(alvo)
  if not cfg.comboJunto and not Pala.semParede() or not alvo:isPlayer() or not alvoCerco() then acertar = nil return false end
  if alvo:getHealthPercent() <= cfg.pvpFinalHp then return false end -- finalizar: cada um o mais rapido que der
  local eu, ref = player:getName(), nil
  for _, s in ipairs(outros()) do
    local v = vistos[s.nome]
    if s.nome < eu and now - v.bEm < 2500 and (not ref or s.nome < ref.nome) then ref = { nome = s.nome, v = v } end
  end
  if not ref then acertar = nil return false end
  if acertar then -- esperando o golpe dele
    if ref.v.bEm > acertar or now - acertar > 1100 then acertar = nil return false end
    return true
  end
  local fase = (now - ref.v.bEm) % 1000
  if fase > 200 and fase < 900 and (acertoId ~= alvo:getId() or now - acertoEm > 10000) then
    acertoId, acertoEm, acertar = alvo:getId(), now, now
    return true
  end
  return false
end

-- ---------------------------------------------------------------- respostas do servidor
onTextMessage(function(_, text)
  if not ultima then return end
  local t = text:lower()
  if now - ultima.t < 900 and #(ultima.resposta or "") < 200 and not t:find("mana") and not t:find("lose") and not t:find("loot") and not t:find("gained") and not t:find("heal") then
    ultima.resposta = (ultima.resposta and ultima.resposta .. " | " or "") .. (now - ultima.t) .. "ms " .. text:sub(1, 60)
  end
  if now - ultima.t < 600 and not t:find("advanced") and not t:find("downgraded") and (t:find("vocation") or t:find("magic level") or t:find("not have the required level") or t:find("cannot use this rune")) then
    if ultima.id == MW then semMw = now + 600000 elseif ultima.id == PARA then semPara = now + 600000 else semWg = now + 600000 end
    Pala.arquivo("revide.txt", "este char nao pode usar a runa " .. ultima.id .. ": " .. text)
    ultima = nil
    return
  end
  -- a runa foi pedida ("Using the last...") e recusada na mesma hora: segura as magias e tenta de novo ja, em vez de perder a vez
  if t:find("magic wall") or t:find("wild growth") or t:find("paraly") then ultima.pedida = now return end
  if t:find("multi client") then
    if ultima.id == PARA and now - ultima.t < 400 then semPara, paraEm = now + 700, -1e9 Pala.runaDevolve(200) end -- quem nao pode atacar tambem nao pode paralisar
    return
  end
  if not ultima.pedida or now - ultima.pedida > 260 or ultima.recusada then return end
  if ultima.tile and temParede(ultima.tile) then return end -- saiu: a recusa foi de outra coisa
  local cansado, cheio = t:find("exhaust"), t:find("not enough room")
  if not cansado and not cheio then return end
  ultima.recusada = true
  if now - (recusaDesde or -1e9) > 4000 then recusaDesde = now end
  if now - recusaDesde > 2600 then return end
  Pala.grupoUsou(1, 340) -- insistir a cada instante so gasta a vez
  segura = now + 450
  if ultima.id == PARA then paraEm = now - 5000
  else
    cerco.t, cerco.solta = -1e9, nil
    if cansado then -- o quadrado continua livre: posso usar o mesmo
      table.remove(minhas)
      table.remove(jogadas)
      if Pala.navePublicar then Pala.navePublicar() end
    end
  end
end)

-- ---------------------------------------------------------------- quadro na aba PVP
macro(1000, function()
  if not Pala.quadroCerco then return end
  local r = runas()
  local l = { "MW " .. itemAmount(MW) .. "   Destroy " .. itemAmount(DESTROY) .. "\nParalyze " .. itemAmount(PARA) .. "   SD " .. itemAmount(3155) + itemAmount(3150) }
  for _, s in ipairs(outros()) do
    local x = s.cerco.r or {}
    table.insert(l, s.nome .. ": MW " .. (x.mw or 0) .. "  Par " .. (x.pa or 0))
  end
  if tentadas > 0 then table.insert(l, "Paredes que sairam: " .. nasceram .. " de " .. tentadas) end
  if Pala.semParede() then table.insert(l, "MW PARADA: paralyze e combo") elseif r.mw + r.wg == 0 and cfg.cerco then table.insert(l, "SEM MW: runas em bp aberta") end
  local t = table.concat(l, "\n")
  if Pala.quadroCerco:getText() ~= t then Pala.quadroCerco:setText(t) end
end)

-- o que eu fiz logo antes: ajuda a entender uma parede que nao saiu
local falei = {}
onTalk(function(nome, _, _, texto) if nome == player:getName() then table.insert(falei, { t = now, x = texto }) if #falei > 4 then table.remove(falei, 1) end end end)
function Pala.oQueFalei(t0) local r = "" for _, f in ipairs(falei) do if t0 - f.t < 2500 then r = r .. " | " .. f.x .. " " .. (t0 - f.t) .. "ms antes" end end return r end
-- TESTE DAS RECARGAS (pedido de fora): mede quando a parede nasce e o que atrapalha o que. o.casos = { "MW 800 MW", "PAR 2000 MW", "SD 50 MAGIA" }
local teste
local function ouvir(t) if teste and teste.l and #teste.l < 260 then teste.l = teste.l .. (now - teste.t) .. "ms " .. t:sub(1, 38) .. " | " end end
onTextMessage(function(_, t)
  if t:find("due to your attack") then return ouvir("DANO " .. (t:match("loses (%d+)") or "?")) end
  if not t:find("hitpoints") and not t:find("mana") and not t:find("oot") and not t:find("gained") and not t:find("segundos") then ouvir(t) end
end)
onTalk(function(nome, _, _, texto) if nome == player:getName() then ouvir("FALOU " .. texto) end end)
function Pala.testarMw(o)
  if isInPz() then return Pala.arquivo("mw.txt", "teste de MW: estou na PZ") end
  local usados, alvoMw = {}, nil
  local function quadrado()
    local l = {}
    for x = -6, 6 do for y = -5, 5 do
      local q = { x = posx() + x, y = posy() + y, z = posz() }
      local tile = math.max(math.abs(x), math.abs(y)) >= 3 and g_map.getTile(q)
      if tile and (usados[q.x .. "," .. q.y] or -1e9) < now - 23000 and tile:isWalkable() and not tile:hasCreature() and tile:canShoot() and not temParede(tile) and tile:getTopUseThing() then table.insert(l, { q = q, tile = tile }) end
    end end
    return l[math.random(1, math.max(1, #l))]
  end
  local function bicho() local t = g_game.getAttackingCreature() return t and t:isMonster() and t:getHealthPercent() > 30 and getDistanceBetween(pos(), t:getPosition()) <= 4 and t end
  local function runa(id) local b = bicho() if not b or itemAmount(id) == 0 then return false end useWith(id, b) return true end
  local FAZ = {
    MW = function()
      local s = quadrado()
      if not s then return false end
      usados[s.q.x .. "," .. s.q.y] = now
      useWith(MW, s.tile:getTopUseThing())
      local t0, nasceu = now, false
      for i = 1, 50 do schedule(i * 25, function()
        local t = g_map.getTile(s.q)
        if not nasceu and t and temParede(t) then nasceu = true ouvir("NASCEU em " .. (now - t0)) end
      end) end
      return true
    end,
    SD = function() return runa(3155) end, PAR = function() return runa(PARA) end,
    MAGIA = function()
      local b = bicho()
      if not b then return false end
      for _, w in ipairs(Pala.voc().ataque) do
        local s = SPELLS[w]
        if s and not s.forma and s.gcd ~= 0 and lvl() >= s.lvl and mana() > s.mana * 2 and getDistanceBetween(pos(), b:getPosition()) <= (s.r or 1) then say(w) return true end
      end
      return false
    end,
    ESP = function()
      if not bicho() then return false end
      for _, w in ipairs(Pala.voc().especial) do
        local s = SPELLS[w]
        if s and not s.forma and lvl() >= s.lvl and mana() > s.mana * 2 then say(w) return true end
      end
      return false
    end,
    CURA = function() say(cfg.voc == "EK" and "exura ico" or "exura") return true end,
  }
  if o and o.ritmo then -- PROVA: o ritmo de luta de verdade por o.ritmo segundos: parede, golpe, parede, golpe
    local fim, vezMw, n, ok, golpes = now + o.ritmo * 1000, true, 0, 0, 0
    Pala.mudo = fim
    local function passo()
      if now >= fim or isInPz() or Pala.emPvp or Pala.revidando() or alvoCerco() then
        Pala.mudo = 0
        return schedule(1200, function() Pala.arquivo("mw.txt", "PROVA DO RITMO: " .. ok .. " paredes nasceram de " .. n .. ", " .. golpes .. " golpes no meio, eco " .. math.floor(Pala.eco) .. ", folga " .. cfg.runaFolga) end)
      end
      if Pala.runaPronta() then
        local s = quadrado()
        if vezMw and s then
          vezMw, n, usados[s.q.x .. "," .. s.q.y] = false, n + 1, now
          local t0, meu = now, { t = now, l = "" }
          teste = meu
          useWith(MW, s.tile:getTopUseThing())
          Pala.grupoUsou(1, cfg.mwCd)
          schedule(900, function() local t = g_map.getTile(s.q) if t and temParede(t) then ok = ok + 1 Pala.folgaRuna(true) else if t and not t:hasCreature() then Pala.folgaRuna(false) end Pala.arquivo("mw.txt", "prova: faltou " .. s.q.x .. "," .. s.q.y .. (t and t:hasCreature() and " (tinha bicho em cima)" or "") .. " [" .. meu.l .. "]" .. Pala.oQueFalei(t0)) end if teste == meu then teste = nil end end)
        else
          local b, id = bicho(), cfg.voc == "ED" and itemAmount(PARA) > 0 and PARA or 3155
          if b and itemAmount(id) > 0 then useWith(id, b) Pala.grupoUsou(1, id == PARA and PARA_MS or 1000) golpes = golpes + 1 end
          vezMw = true
        end
      end
      schedule(50, passo)
    end
    return passo()
  end
  local fila = {}
  for _ = 1, o and o.vezes or 2 do for _, c in ipairs(o and o.casos or { "MW 800 MW", "MW 1000 MW" }) do table.insert(fila, c) end end
  local i, espera0 = 0, now
  Pala.arquivo("mw.txt", "TESTE: " .. #fila .. " casos, eco " .. math.floor(Pala.eco))
  local function proximo()
    if i >= #fila or isInPz() or Pala.emPvp or Pala.revidando() or alvoCerco() then Pala.mudo, teste = 0, nil return Pala.arquivo("mw.txt", "FIM do teste") end
    if hppercent() < 70 or manapercent() < 50 then Pala.mudo = 0 return schedule(1500, proximo) end
    local caso = fila[i + 1]
    local a, ms, b = caso:match("^(%u+) (%d+) (%u+)$")
    Pala.mudo = now + 9000
    schedule(3000, function() -- todas as recargas ja acabaram
      if Pala.emPvp or Pala.revidando() or alvoCerco() then return proximo() end -- apareceu briga: o teste acaba na hora
      teste = { t = now, l = "" }
      if not FAZ[a]() then -- sem bicho por perto: espera ate 25 s
        teste, Pala.mudo = nil, 0
        if now - espera0 > 25000 then i, espera0 = i + 1, now end
        return schedule(700, proximo)
      end
      i, espera0 = i + 1, now
      schedule(tonumber(ms), function() ouvir("==" .. b .. (FAZ[b]() and "" or " SEM ALVO")) end)
      schedule(tonumber(ms) + 700, function() Pala.arquivo("mw.txt", caso .. ": " .. (teste and teste.l or "")) teste = nil proximo() end)
    end)
  end
  proximo()
end
