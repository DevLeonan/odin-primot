-- AMIGOS: jogar junto com quem esta em OUTRO computador, pela party do jogo. A lista de nicks fica em aliados.lua.
-- Os clients conversam no canal da party com mensagens curtas ("odin A 123"). Nao passa por servidor de fora,
-- so quem esta na party le, e o nome de quem mandou vem do proprio jogo: ninguem de fora consegue dar ordem.
Pala.usarAba("Tools")
for k, v in pairs({ amigos = false, amigoSegue = false, amigoAtaque = true, amigoCombo = true, amigoPk = true, amigoSemCaveira = false, amigoNomes = "", amigoEspera = true }) do
  if cfg[k] == nil then cfg[k] = v end
end
local CANAL = 1 -- canal da party no 8.60
local EU = player:getName()
-- nomes digitados na versao antiga vao para a lista nova, uma vez so
if not cfg.amigosV2 then cfg.amigosV2, cfg.amigos = true, true end -- quem entrar na party ja aparece na aba PARTY. Obedecer continua so para quem voce aceitar
if cfg.amigoNomes ~= "" then
  schedule(3000, function()
    for n in tostring(cfg.amigoNomes):gmatch("[^,;\n]+") do if #n:gsub("%s", "") > 1 then Pala.porNaLista("amigos", n) end end
    cfg.amigoNomes = ""
  end)
end

Pala.titulo("Jogar com amigos", true)
Pala.switch("amigos", "Ligado neste char", "Convida os amigos da lista para a party e joga junto. Na nave, basta ligar no lider")
local digitado = ""
Pala.texto("Nick do amigo")
local campo = UI.TextEdit("", function(_, t) digitado = t end)
campo:setTooltip("O nick como aparece no jogo")
Pala.botao("ADICIONAR AMIGO", function()
  if not Pala.porNaLista("amigos", digitado) then return end
  campo:setText("")
  if not Pala.naveMC() then cfg.amigos = true Pala.refresh("amigos") end
end):setTooltip("O convite de party sai sozinho quando ele aparecer na sua tela")
local MAXAM, linhas = 6, {}
for i = 1, MAXAM do linhas[i] = Pala.linhaNick(function(n) Pala.tirarDaLista("amigos", n) end) end
local bManda = Pala.botao("QUEM MANDA: EU", function() Pala.mudarQuemManda() end)
bManda:setTooltip("Quem manda convida, marca o alvo e puxa o combo. Os dois lados precisam escolher a mesma pessoa. Clique para trocar")
Pala.switch("amigoEspera", "Esperar o amigo", "O CaveBot espera ate 8 s o amigo que ligou Seguir quem manda")
Pala.switch("amigoPk", "PK em um: todos", "Vale a mesma regra do Revidar: bateu primeiro e tem caveira")
Pala.switch("amigoCombo", "Combo junto", "Quem manda clica em COMBO e todos soltam junto")
Pala.switch("amigoSegue", "Seguir quem manda", "So quando o amigo manda: anda atras dele. Desliga o seu CaveBot enquanto segue")
Pala.switch("amigoAtaque", "Atacar o alvo dele", "So quando o amigo manda: ataca o player que ele marcar")
Pala.switch("amigoSemCaveira", "Atacar sem caveira", "CUIDADO: matar player sem caveira da frag e pode dar red")
-- ligado neste char, ou no lider da minha nave
local function ligado()
  if cfg.amigos or Pala.redeLigada() then return true end
  local L = Pala.naveMC() and Pala.naveLider()
  return L and L.am == true or false
end

-- ---------------------------------------------------------------- quem e quem
local LIDER = { [4] = true, [6] = true, [8] = true, [10] = true }
local MEMBRO = { [3] = true, [5] = true, [7] = true, [9] = true }
local amigos = {} -- nome -> { voc, lvl, mw, pa, visto }
local lider -- nome do lider da party (visto pelo escudo)
local function souLiderParty() return LIDER[player:getShield()] == true end
local function naParty() return LIDER[player:getShield()] or MEMBRO[player:getShield()] or false end
macro(500, function()
  if not ligado() or not naParty() then lider = nil return end
  if souLiderParty() then lider = EU return end
  for _, c in ipairs(getSpectators(true)) do
    if c:isPlayer() and not c:isLocalPlayer() and LIDER[c:getShield()] then lider = c:getName() return end
  end
end)
local mandaVisto = -1e9 -- ultima vez que o amigo que manda apareceu na tela
-- o lider da party e de outro PC (ou vai ser: ele esta aqui): a minha nave nao monta party propria
function Pala.amigosParty()
  if cfg.socorroNick and not Pala.quemManda() then return false end -- pelo nick a party do outro e so durante a briga: a minha nave cuida da dela
  if not ligado() or Pala.redeAplicada() then return false end -- com as naves da aba PARTY, o lider de cada nave monta a party dela
  if MEMBRO[player:getShield()] == true and lider ~= nil and not Pala.meuChar(lider) then return true end
  return Pala.quemManda() ~= nil and now - mandaVisto < 60000
end
-- so quem decide neste PC obedece ao amigo; os meus MCs seguem o meu lider de sempre
-- com o socorro pelo nick a party do outro e so durante a briga: entrar nela no templo fazia o lider largar a viagem para seguir quem chamou
local function obedeco() return (not cfg.socorroNick or Pala.quemManda() ~= nil) and ligado() and not Pala.redeAplicada() and not Pala.naveMC() and lider ~= nil and lider ~= EU and not Pala.meuChar(lider) end

-- ---------------------------------------------------------------- mandar (no maximo 1 por segundo: o servidor cala quem fala demais)
local fila, ultimo, calado = {}, -1e9, -1e9
-- O servidor deixa falar umas 4 seguidas e devolve uma de cada vez, devagar. Passou disso ele cala o char: 45 s, 80, 125, 180... cada vez mais,
-- e ninguem recebe o pedido de socorro. Aqui sao no maximo 3 seguidas, e a ultima fica sempre para o que e urgente
local FALAS, REPOE = 3, 3000
local falas, falasEm = FALAS, now
function Pala.caladoPeloServidor() return now < calado end
local function podeFalar(m)
  if now - falasEm >= REPOE then
    local n = math.floor((now - falasEm) / REPOE)
    falas, falasEm = math.min(FALAS, falas + n), falasEm + n * REPOE
  end
  return falas >= (m.urgente and 1 or 2)
end
local function falou() if falas >= FALAS then falasEm = now end falas, ultimo = falas - 1, now end
-- op: urgente, sempre = nao troca a anterior do mesmo tipo, ttl = quanto espera na fila, para = mensagem privada para este nick
function Pala.partyMandar(tipo, texto, op)
  op = op or {}
  if not ligado() or not op.para and not naParty() then return end
  for i = #fila, 1, -1 do if fila[i].tipo == tipo and fila[i].para == op.para and (not op.sempre or fila[i].texto == "odin " .. tipo .. " " .. texto) then table.remove(fila, i) end end -- so interessa o mais novo de cada
  table.insert(fila, op.urgente and 1 or #fila + 1, { tipo = tipo, texto = "odin " .. tipo .. " " .. texto, t = now, ttl = op.ttl or tipo == "O" and 60000 or 4000, para = op.para, urgente = op.urgente })
end
local function mandar(tipo, texto, urgente) Pala.partyMandar(tipo, texto, { urgente = urgente }) end
function Pala.partyCanal() return CANAL end
onTextMessage(function(_, t) -- falou demais: o servidor cala por uns segundos
  t = t:lower()
  if t:find("you are muted") or t:find("you are still muted") then 
    local s = tonumber(t:match("(%d+) second")) or tonumber(t:match("(%d+)")) or 5
    if now >= calado then REPOE = math.min(8000, REPOE * 1.4) Pala.arquivo("amigos.txt", "o servidor me calou por " .. s .. " s") end -- ainda foi demais: passo a falar menos
    calado, falas, falasEm = now + 1000 * math.min(900, s + 1), 0, now + 1000 * math.min(900, s + 1)
  end
end)
-- 30/12: o char entrou no jogo de novo e trocou de party. O client dizia que o canal Party continuava aberto, mas o servidor ja tinha tirado o char dele:
-- toda mensagem saia em voz alta na tela e NENHUM outro PC recebia. Agora, ao carregar e ao entrar numa party, entra no canal de novo; e se uma
-- mensagem sair em voz alta, para na hora, entra no canal e manda outra vez
local surdo, surdoN, naPartyAntes = true, 0, false
local function canalAberto()
  if surdo then return false end
  local ok, t = pcall(function() return modules.game_console.channels end)
  return ok and type(t) == "table" and t[CANAL] ~= nil
end
-- o servidor so cria o canal da party depois que alguem pede a lista de canais: pede, acha "Party", entra e fecha a janela
local pediuCanal, ultimaNoCanal = -1e9, nil
local function abrirCanal()
  pediuCanal = now
  local G2, console = modules.corelib, modules.game_console
  local aba
  pcall(function() aba = console.consoleTabBar:getCurrentTab() end)
  local fn
  fn = function(l)
    pcall(function() G2.disconnect(g_game, { onChannelList = fn }) end)
    for _, x in pairs(l) do if tostring(x[2]) == "Party" then CANAL = tonumber(x[1]) or CANAL g_game.joinChannel(CANAL) schedule(900, function() surdo = false end) end end
    schedule(150, function() pcall(function() if console.channelsWindow then console.channelsWindow:destroy() end end) end)
    schedule(700, function() pcall(function() if aba then console.consoleTabBar:selectTab(aba) end end) end) -- devolve a aba que voce estava lendo
  end
  pcall(function() G2.connect(g_game, { onChannelList = fn }) g_game.requestChannels() end)
end
macro(100, function()
  if not ligado() then fila = {} return end
  for i = #fila, 1, -1 do if now - fila[i].t > fila[i].ttl then table.remove(fila, i) end end -- velha: nao serve mais
  if now < calado then return end
  if fila[1] and not podeFalar(fila[1]) then return end
  if fila[1] and fila[1].para and now - ultimo >= 1200 then
    local m = table.remove(fila, 1)
    falou()
    return g_game.talkPrivate(5, m.para, m.texto)
  end
  local np = naParty() == true
  if np and not naPartyAntes then surdo, surdoN, pediuCanal = true, 0, math.min(pediuCanal, now - 17000) end -- party nova: o canal e outro. 3 s para ela se formar
  naPartyAntes = np
  if not np then return end
  if not canalAberto() then -- sem o canal aberto a mensagem sairia como fala normal: nunca manda
    if now - pediuCanal > (surdoN > 3 and 60000 or 20000) then abrirCanal() end
    return
  end
  local m = fila[1]
  if not m or m.para or now - ultimo < 1200 or now - pediuCanal < 1500 then return end
  table.remove(fila, 1)
  falou()
  ultimaNoCanal = m
  g_game.talkChannel(7, CANAL, m.texto)
end)
onTalk(function(nome, _, modo, texto, canal)
  if nome ~= EU or type(texto) ~= "string" or not texto:find("^odin %u ") then return end
  if modo == 7 and canal == CANAL then surdoN = 0 return end -- chegou no canal: esta valendo
  if modo ~= 1 then return end -- so interessa a que saiu em voz alta
  if not surdo then
    surdo, surdoN = true, surdoN + 1
    Pala.arquivo("amigos.txt", "a mensagem saiu em voz alta: o servidor me tirou do canal Party. Entrando de novo (" .. surdoN .. ")")
    if surdoN <= 3 then pediuCanal = math.min(pediuCanal, now - 19500) end
  end
  local m = ultimaNoCanal
  if m and m.texto == texto and not m.repetida and now - m.t < 30000 then m.repetida, m.ttl = true, now - m.t + 12000 table.insert(fila, 1, m) end
end)
-- tem alguem de outro computador na minha party? Sem ninguem, nao fala nada no canal
local temEm, tem = -1e9, false
local function temFora()
  if now - temEm < 1500 then return tem end
  temEm, tem = now, Pala.redeLigada()
  for _, a in pairs(Pala.redeEstados) do if now - (a.ouviO or -1e9) < 120000 then tem = true end end
  if not tem then for _, c in ipairs(getSpectators(false)) do if c:isPlayer() and not c:isLocalPlayer() and c:isPartyMember() and not Pala.meuChar(c:getName()) then tem = true break end end end
  return tem
end
-- apresentacao: quem sou e que runas tenho (o cerco divide os quadrados com isso)
local apresentou, chaveAntes = -1e9, nil
macro(1000, function()
  if not ligado() or not naParty() or not temFora() then chaveAntes = nil return end
  local r = itemAmount(3180) > 0 and 1 or 0
  local p = itemAmount(3165) > 0 and 1 or 0
  local chave = cfg.voc .. " " .. lvl() .. " " .. r .. " " .. p
  if now - apresentou > 45000 or not chaveAntes or chaveAntes ~= chave and now - apresentou > 10000 then
    apresentou, chaveAntes = now, chave
    mandar("O", chave)
    if cfg.amigoSegue and not Pala.naveMC() then mandar("S", "1") end
    if (Pala.quemManda() or Pala.redeLigada() or cfg.amigos) and (not Pala.naveMC() or not Pala.meuChar(Pala.liderNave() or "")) then -- conta para o outro lado quais chars sao meus
      local l = {}
      for _, x in ipairs(Pala.meusChars()) do if #l < 7 and x.nome ~= EU then table.insert(l, x.nome) end end
      if #l > 0 then mandar("M", table.concat(l, ",")) end
    end
  end
end)
local alvoMandado, pkMandado, pkEm = nil, nil, -1e9
macro(100, function()
  if not ligado() or not naParty() or not temFora() then return end
  if souLiderParty() and not Pala.redeAplicada() then
    local t = g_game.getAttackingCreature()
    local id = t and t:isPlayer() and not Pala.aliado(t) and t:getId() or 0
    if id ~= (alvoMandado or 0) then alvoMandado = id mandar("A", tostring(id), true) end
  end
  if cfg.amigoPk then
    local pk = Pala.meuPk and Pala.meuPk() or nil
    if pk and (pk ~= pkMandado or now - pkEm > 15000) then pkMandado, pkEm = pk, now mandar("P", pk, true) end
  end
end)
function Pala.amigosCombo(id) if ligado() and souLiderParty() then mandar("C", tostring(id), true) end end

-- ---------------------------------------------------------------- ouvir
local alvo, pks = nil, {}
local extras = {} -- outros chars dos amigos: nome minusculo -> quando soube
onTalk(function(nome, _, _, texto, canal)
  if not ligado() or canal ~= CANAL or nome == EU or type(texto) ~= "string" then return end
  local tipo, resto = texto:match("^odin (%u) (.+)$")
  if not tipo then return end
  if tipo == "O" then
    local voc, l, mw, pa = resto:match("^(%u%u) (%d+) ([01]) ([01])$")
    if voc then amigos[nome] = { nome = nome, voc = voc, lvl = tonumber(l), mw = tonumber(mw), pa = tonumber(pa), visto = now } end
  elseif tipo == "S" then if amigos[nome] then amigos[nome].segue = now end
  elseif tipo == "M" then -- os outros chars de um amigo da minha lista: entram na party tambem
    if Pala.ehAmigo(nome) then for n in resto:gmatch("[^,]+") do if #n <= 30 then extras[n:lower()] = now end end end
  elseif tipo == "P" then
    if #resto <= 40 then pks[resto] = now end
  elseif nome == lider then -- alvo e combo: so do lider da party
    local id = tonumber(resto:match("^(%d+)$"))
    if not id then return end
    if tipo == "A" then alvo = id > 0 and { id = id, t = now } or nil
    elseif tipo == "C" and cfg.amigoCombo and obedeco() then
      local c = g_map.getCreatureById(id)
      if c and (not c:isPlayer() or cfg.amigoSemCaveira or Pala.comCaveira(c)) and not Pala.aliado(c) then Pala.soltarCombo(id) end
    end
  end
end)

-- PK avisado por um amigo: quem escolhe o foco e o revide, com as mesmas regras (caveira obrigatoria)
function Pala.amigosPk()
  if not ligado() or not cfg.amigoPk or not naParty() then return end
  local melhor, t
  for n, em in pairs(pks) do
    if now - em > 60000 then pks[n] = nil elseif not t or em > t then melhor, t = n, em end
  end
  return melhor
end
-- para o cerco: quem esta na party e na tela conta como um da nave
function Pala.amigosLista()
  local l = {}
  if not ligado() or not naParty() then return l end
  for nome, a in pairs(amigos) do
    if now - a.visto > 120000 then amigos[nome] = nil
    elseif not Pala.meuChar(nome) and not (Pala.redeAplicada() and Pala.redeTem(nome)) then
      local c = getPlayerByName(nome)
      if c and c:isPartyMember() then
        a.cerco = a.cerco or { j = {}, p = 0, b = 0 }
        a.cerco.r = { mw = a.mw, wg = 0, pa = a.pa }
        a.pos = c:getPosition()
        table.insert(l, a)
      end
    end
  end
  table.sort(l, function(a, b) return a.nome < b.nome end)
  return l
end

-- ---------------------------------------------------------------- obedecer
local atacou, visto, andou, usou = -1e9, nil, -1e9, -1e9
macro(100, function()
  if not obedeco() or hppercent() <= 0 then return end
  -- alvo
  if cfg.amigoAtaque and not Pala.revidando() and not isInPz() then
    local c = alvo and now - alvo.t < 120000 and g_map.getCreatureById(alvo.id)
    local serve = c and c:isPlayer() and not Pala.aliado(c) and c:getPosition() and c:getPosition().z == posz() and (cfg.amigoSemCaveira or Pala.comCaveira(c))
    if serve and g_game.getAttackingCreature() ~= c and now - atacou > 400 then
      atacou = now
      if not Pala.maoFechada() and g_game.isSafeFight() ~= not cfg.amigoSemCaveira then g_game.setSafeFight(not cfg.amigoSemCaveira) end
      g_game.attack(c)
    end
  end
  -- seguir
  if not cfg.amigoSegue then return end
  if CaveBot.isOn() or Pala.indo() then CaveBot.setOff() if Pala.indo() then Pala.cancelarIda() end cfg.querCacar = false end
  if #Pala.teclasDeAndar() > 0 or Pala.revidando() or Pala.correrAtras() then return end
  local c = getCreatureByName(lider)
  local p = c and c:getPosition()
  if p and p.z == posz() then
    visto = { x = p.x, y = p.y, z = p.z, t = now }
    if getDistanceBetween(pos(), p) > 1 and now - andou > 90 then
      andou = now
      if not Pala.liso(visto, { prec = 1, raio = 30, dono = "amigo" }) then autoWalk(visto, 20, { ignoreNonPathable = true, precision = 1 }) end
    end
    return
  end
  -- saiu da tela: vai onde ele estava; escada, buraco ou portal colado ali, passa por ele
  if not visto or visto.z ~= posz() or now - visto.t > 30000 or now - andou < 700 then return end
  andou = now
  if getDistanceBetween(pos(), visto) > 1 then return autoWalk(visto, 40, { ignoreNonPathable = true, precision = 0, allowUnseen = true }) end
  local melhor, md
  for x = -2, 2 do for y = -2, 2 do
    local q = { x = visto.x + x, y = visto.y + y, z = visto.z }
    local d = math.max(math.abs(x), math.abs(y))
    if Pala.corEscada(q) and (not md or d < md) then melhor, md = q, d end
  end end
  if not melhor then return end
  if getDistanceBetween(pos(), melhor) <= 1 and now - usou > 1500 then
    usou = now
    local tile = g_map.getTile(melhor)
    local coisa = tile and tile:getTopUseThing()
    if coisa and not tile:isWalkable() then return g_game.use(coisa) end
  end
  autoWalk(melhor, 10, { ignoreNonPathable = true, precision = 0 })
end)

-- ---------------------------------------------------------------- party sozinha com os amigos da lista
local convites, ocupado, convidouEm, convidado = {}, {}, -1e9, nil -- nome minusculo -> { n = quantos, t = ultimo }
onTextMessage(function(_, t)
  if not convidado or now - convidouEm > 1500 then return end
  local l = t:lower()
  if l:find("already") and l:find("party") then ocupado[convidado] = now end
end)
local entrouEm = -1e9
local function entrar(c) if now - entrouEm > 2500 then entrouEm = now g_game.partyJoin(c:getId()) end end
macro(700, function()
  if not ligado() or hppercent() <= 0 or Pala.redeAplicada() then return end
  local manda = Pala.quemManda()
  if not manda and cfg.socorroNick then return end -- cada nave na sua party: so junta na hora do PvP (socorro.lua)
  if manda then -- o amigo manda: eu e os meus MCs saimos da nossa party e entramos na dele
    local c = getPlayerByName(manda)
    if not c then return end
    mandaVisto = now
    if c:isPartyMember() then return end
    if c:getShield() == 1 and not naParty() then return entrar(c) end
    if naParty() and (lider == EU or lider and Pala.meuChar(lider)) and now - entrouEm > 5000 and (not isInFight() or isInPz()) then
      entrouEm = now
      g_game.partyLeave()
    end
    return
  end
  if Pala.naveMC() or now - convidouEm < 1200 then return end -- eu mando: so o lider da nave (ou o char sozinho) convida
  for _, c in ipairs(getSpectators(false)) do
    local k = c:isPlayer() and not c:isLocalPlayer() and c:getName():lower()
    if k and (Pala.ehAmigo(k) or extras[k] and now - extras[k] < 600000) and not c:isPartyMember() then
      local v = convites[k] or { n = 0, t = -1e9, ini = now }
      convites[k] = v
      if c:getShield() == 1 and not naParty() and now - v.ini > 8000 and EU:lower() > k then return entrar(c) end -- os dois mandam: um cede
      if c:getShield() == 0 and (souLiderParty() or not naParty()) and now - v.t > (v.n < 3 and 3000 or 20000) then
        v.n, v.t, convidouEm, convidado = v.n + 1, now, now, k
        return g_game.partyInvite(c:getId())
      end
    end
  end
  if souLiderParty() and Pala.ligarShare then Pala.ligarShare() end
end)

-- ---------------------------------------------------------------- esperar o amigo que me segue
local pertoEm, esperaDesde, desisti = {}, nil, {}
macro(400, function()
  if not cfg.amigoEspera or cfg.huntJeito == "correndo" or Pala.redeAplicada() or not ligado() or lider ~= EU or CaveBot.isOff() or Pala.revidando() or Pala.noTemplo() then esperaDesde = nil return end
  local longe
  for nome, a in pairs(amigos) do
    if a.segue and now - a.segue < 120000 and not Pala.meuChar(nome) then
      local c = getPlayerByName(nome)
      local d = c and c:getPosition() and c:getPosition().z == posz() and getDistanceBetween(pos(), c:getPosition()) or 99
      if d <= 5 then pertoEm[nome], desisti[nome] = now, nil
      elseif not desisti[nome] and pertoEm[nome] and now - pertoEm[nome] < 15000 then longe = nome end
    end
  end
  if not longe then esperaDesde = nil return end
  esperaDesde = esperaDesde or now
  if now - esperaDesde > 8000 then desisti[longe], esperaDesde = true, nil return end
  CaveBot.delay(700)
end)

-- ---------------------------------------------------------------- situacao de cada um
local function situacao(nome)
  local k, c = nome:lower(), getPlayerByName(nome)
  local a
  for n, x in pairs(amigos) do if n:lower() == k and now - x.visto < 120000 then a = x end end
  if not ligado() then return "desligado neste char", "#8f8f99" end
  if c and c:isPartyMember() or a and naParty() then
    local t = a and "na party: " .. a.voc .. " " .. a.lvl .. (a.segue and now - a.segue < 120000 and ", segue" or "") or "na party, sem ODIN"
    return t, "#8fe39a"
  end
  if not c then return "fora da tela", "#8f8f99" end
  if Pala.quemManda() then return nome:lower() == Pala.quemManda():lower() and "esperando o convite dele" or "na tela", "#ffd97a" end
  if c:getShield() == 2 then return "convidado, falta aceitar", "#ffd97a" end
  if c:getShield() == 1 then return "ele me convidou", "#ffd97a" end
  if ocupado[k] and now - ocupado[k] < 60000 then return "ja esta em outra party", "#ff9a8a" end
  if naParty() and not souLiderParty() then return "so o lider convida", "#ff9a8a" end
  return "convidando", "#ffd97a"
end
macro(500, function()
  local l = Pala.listaDe("amigos")
  for i, x in ipairs(linhas) do
    if l[i] then local t, cor = situacao(l[i]) x.por(l[i], t, cor) else x.por(nil) end
  end
  local m = Pala.quemManda()
  local t = "QUEM MANDA: " .. (m and (#m > 12 and m:sub(1, 11) .. "." or m):upper() or "EU")
  if bManda:getText() ~= t then bManda:setText(t) end
end).palaTrava = true
function Pala.amigosSituacao() local r = {} for _, n in ipairs(Pala.listaDe("amigos")) do r[#r + 1] = n .. ": " .. situacao(n) end return table.concat(r, " | ") end

-- teste: o canal da party funciona neste servidor?
local testando = 0
onTalk(function(nome, _, modo, texto, canal) if now < testando and type(texto) == "string" and texto:find("^odin") then Pala.arquivo("amigos.txt", "ouvi de " .. tostring(nome) .. " canal " .. tostring(canal) .. " modo " .. tostring(modo) .. ": " .. texto) end end)
onTextMessage(function(_, t) if now < testando and not t:find("hitpoints") and not t:find("experience") and not t:find("oot") and not t:find("mana") then Pala.arquivo("amigos.txt", "servidor: " .. t) end end)
function Pala.testarParty()
  testando = now + 12000
  if not canalAberto() then abrirCanal() end
  schedule(3500, function()
    Pala.arquivo("amigos.txt", "canal aberto: " .. tostring(canalAberto()))
    if canalAberto() then g_game.talkChannel(7, CANAL, "odin T " .. EU) end
  end)
end
