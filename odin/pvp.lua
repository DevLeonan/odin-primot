-- PVP: cura reforcada, alvo, kite, paredes, runas por tecla e painel do alvo
-- So ataca sozinho quem esta na sua lista de inimigos ou bateu em voce primeiro.
Pala.usarAba("PVP")
local topo = setupUI([[
UIWidget
  height: 43

  UIWidget
    id: marca
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    width: 176
    height: 40
    phantom: true
]])
topo.marca:setImageSource(Pala.img .. "pvp_topo")
Pala.animar(function(t) topo.marca:setOpacity(Pala.emPvp and 0.7 + 0.3 * math.sin(t / 150) or 1) end)
local placar = Pala.texto("", "#e0988c")
topo.odinFixa, placar.odinFixa = true, true
Pala.switch("fxPlacar", "Tela de vitoria e derrota", "Matou um player: quem bateu mais, tempo da luta, MW e paralyze. Morreu para um: quem te bateu")
Pala.switch("rivaisHud", "Top 3 dos rivais", "Cartao na tela: quem nos matou por ultimo, quem mais nos mata e quem mais matamos")
Pala.titulo("Revidar PK", true)
Pala.switch("revide", "Nave toda no PK", "Player bateu PRIMEIRO em um char da nave e esta com caveira: todos atacam e seguem ele com a magia mais forte. Esc solta")
Pala.switch("revideMatar", "Nao larga ate matar", "Persegue por ate 1 min fora da tela e volta nele se aparecer de novo com caveira nos proximos 15 min. Esc solta")
Pala.switch("revideSolo", "Tambem fora da nave", "O char que caca sozinho tambem revida")
local estadoRevide = Pala.texto("", "#a9a9b5")
macro(300, function()
  local f = Pala.revidando() and Pala.focoPk()
  local t = not cfg.revide and "Desligado" or f and "REVIDANDO: " .. f or "So quem bateu primeiro\ne esta com caveira"
  if estadoRevide:getText() ~= t then estadoRevide:setText(t) estadoRevide:setColor(f and "#ff7a6a" or "#a9a9b5") end
end)

Pala.titulo("Modo da briga", true)
local bMw = Pala.botao("PARAR MW", function() Pala.trocarParede() end)
bMw:setTooltip("Um clique e a nave toda para de jogar magic wall e fica no paralyze e no combo. Outro clique liga de novo")
macro(200, function()
  if not Pala.semParede then return end
  local sem = Pala.semParede()
  local t = sem and "LIGAR MW DE NOVO" or "PARAR MW: SO COMBO"
  if bMw:getText() ~= t then bMw:setText(t) bMw:setColor(sem and "#ffc4bb" or "#c8f7cd") end
end)
Pala.titulo("Ignorar", true)
local bIgnorar = Pala.botao("IGNORAR ALVO", function() Pala.ignorarAlvo() end)
bIgnorar:setTooltip("A nave toda para de atacar e perseguir este player e segue a hunt, mesmo se ele continuar batendo. Cura e defesa continuam")
-- um botao por player ignorado: clicou, sai da lista e a nave volta a bater nele
local MAXIG = 6
local linhasIg = {}
for i = 1, MAXIG do
  local w
  w = Pala.botao("BATER DE NOVO " .. i, function() if linhasIg[i].nome then Pala.voltarABater(linhasIg[i].nome) end end)
  w:setTooltip("Tira este player dos ignorados: a nave volta a bater nele")
  linhasIg[i] = { w = w }
end
local bVoltar = Pala.botao("TIRAR TODOS", function() Pala.pararDeIgnorar() end)
bVoltar:setTooltip("Limpa a lista: a nave volta a bater em todos que estavam ignorados")
local quadroIgnorar = Pala.texto("Ninguem ignorado", "#7d7d88")
if type(cfg.ignorarMin) ~= "number" then cfg.ignorarMin = 60 end
Pala.slider("ignorarMin", "Ignorar por %d min", 5, 240)
local function mudar(w, t) if w:getText() ~= t then w:setText(t) end end
local listaAntes = nil
local function listar()
  if not Pala.ignoradosLista then return end
  local l = Pala.ignoradosLista()
  for i, x in ipairs(linhasIg) do
    x.nome = l[i] and l[i].nome or nil
    if l[i] then mudar(x.w, "BATER: " .. (#x.nome > 13 and x.nome:sub(1, 12) .. "." or x.nome) .. " (" .. l[i].min .. "m)") end
    if (listaAntes or -1) ~= #l then x.w:setVisible(l[i] ~= nil) end
  end
  if listaAntes ~= #l then
    bVoltar:setVisible(#l > 1)
    mudar(quadroIgnorar, #l == 0 and "Ninguem ignorado" or "Clique no nome para\nvoltar a bater nele")
    quadroIgnorar:setHeight(#l == 0 and 16 or 30)
    listaAntes = #l
  end
end
macro(300, function()
  if not Pala.quemIgnorar then return end
  local q = Pala.quemIgnorar()
  mudar(bIgnorar, q and "IGNORAR " .. (#q > 14 and q:sub(1, 13) .. "." or q) or "IGNORAR ALVO")
  listar()
end).palaTrava = true

Pala.titulo("Cerco em equipe", true)
if cfg.maoFechada == nil then cfg.maoFechada = true end
Pala.switch("maoFechada", "Maozinha fechada no PVP", "No modo PVP ou brigando com player, o botao PvP do client fica sempre fechado. Acabou, volta a abrir. Com ela fechada, bater em quem nao tem caveira da caveira")
Pala.switch("cerco", "MW: cada um no seu sqm", "Fecha a fuga do alvo com magic wall. Cada char joga num quadrado diferente, na frente e dos lados")
Pala.switch("paraEquipe", "Paralyze em rodizio", "Quem pode usar joga quando o alvo esta rapido. Um de cada vez")
Pala.switch("pvpChutar", "EK chuta o alvo parado", "Alvo parado num canto: o Knight empurra ele para fora, para o druid paralisar e a jaula fechar")
if type(cfg.chuteMs) ~= "number" or not cfg.chuteV2 then cfg.chuteMs, cfg.chuteV2 = 50, true end
Pala.slider("chuteMs", "Pausa entre chutes: %d ms", 0, 2000)
Pala.switch("comboJunto", "SD e magia no mesmo instante", "Os MCs soltam o golpe junto com o lider, para nao dar tempo de curar")
Pala.switch("cercoWg", "Druid usa WG sem MW", "Sem magic wall na bp, o druid fecha com wild growth")
Pala.slider("cercoHp", "Cercar com HP <= %d%", 20, 100)
if not cfg.cercoV2 then cfg.cercoPvp, cfg.cercoV2 = true, true end
Pala.switch("cercoPvp", "Usar em todo PvP", "Desligado: so no Revidar PK. Ligado: tambem no player que voce marcar. Na nave vale a opcao do lider")
Pala.quadroCerco = Pala.texto("", "#d8d8de")

Pala.titulo("Defesa", true)
Pala.switch("pvpCura", "Cura reforcada", "Quando um player te ataca ou e o seu alvo, cura e potion passam a usar os valores abaixo")
Pala.slider("pvpHp", "Potion com HP <= %d%", 50, 99)
Pala.slider("pvpForte", "Cura forte: HP <= %d%", 50, 99)
Pala.switch("pvpEquip", "SSA e ring no PvP", "Em combate com player, equipa os itens de emergencia (aba Util) mais cedo")
Pala.slider("pvpEquipHp", "Equipar com HP <= %d%", 30, 95)
Pala.switch("pvpAntiPush", "Anti-push", "Com inimigo colado, joga gold coin no seu piso para dificultar o push (gasta moedas)")

Pala.titulo("Ataque PvP", true)
Pala.switch("pvpTravar", "Grudar no alvo", "Se o player marcado sumir e voltar, ataca de novo. Esc solta")
Pala.switch("pvpFraco", "Focar o mais fraco", "Entre inimigos e quem te atacou, marca o que tem menos vida")
Pala.switch("pvpFinal", "Finalizador", "Alvo com pouca vida recebe tudo: SD e magias sem guardar mana")
Pala.slider("pvpFinalHp", "Finalizar com HP <= %d%", 5, 60)
Pala.switch("pvpParalyze", "Paralyze em fuga", "Alvo player se afastando leva runa de paralyze (a cada 4s)")
Pala.switch("pvpMwFuga", "MW em fuga", "Alvo player com pouca vida fugindo leva magic wall na frente (a cada 3s)")
Pala.switch("pvpCorrer", "Correr na frente", "Player marcado: corre para onde ele vai estar e fecha a passagem, sem usar o follow. Os MCs correm junto. Andando na mao, ele nao puxa")
Pala.switch("pvpKite", "Manter distancia", "Anda sozinho para ficar na distancia escolhida do player alvo")
Pala.slider("pvpKiteDist", "Distancia: %d sqm", 2, 7)

local MW, WG, PARALYZE, MSD, SD = 3180, 3156, 3165, 3150, 3155
local DELTA = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } }

-- marca ou desmarca alguem como inimigo (mesma lista do Player Lists)
function Pala.marcarInimigo(nome)
  local lista = storage.playerList.enemyList
  for i, n in ipairs(lista) do
    if n == nome then
      table.remove(lista, i)
      return Pala.aviso(nome .. " saiu da lista de inimigos.", "ok")
    end
  end
  table.insert(lista, nome)
  Pala.aviso(nome .. " agora e INIMIGO.", "perigo")
end

local function agressor(c)
  local t = Pala.agressores[c:getName()]
  return t and now - t < 60000
end
local function inimigo(c)
  return c:isPlayer() and not c:isLocalPlayer() and not c:isPartyMember() and not Pala.daNave(c:getName()) and not Pala.protegido(c:getName()) and not isFriend(c) and (agressor(c) or isEnemy(c))
end
Pala.ehInimigo = inimigo
local function maisFraco()
  local melhor, score
  for _, c in ipairs(getSpectators(false)) do
    if inimigo(c) and c:getHealthPercent() > 0 and not Pala.ignorado(c:getName()) then
      local d = getDistanceBetween(pos(), c:getPosition())
      local s = c:getHealthPercent() + d * 2
      if d <= 7 and (not score or s < score) then melhor, score = c, s end
    end
  end
  return melhor
end
local function alvoPlayer()
  local t = Pala.alvo()
  return t and t:isPlayer() and t or nil
end

-- ---------------------------------------------------------------- teclas
local function parede(id, p)
  local tile = g_map.getTile(p)
  local thing = tile and tile:isWalkable(true) and tile:getTopUseThing()
  if not thing then return false end
  useWith(id, thing)
  Pala.grupoUsou(1, 1000)
  return true
end
local function naFrente(id)
  local t = Pala.alvo()
  if not t then return Pala.aviso("Marque um alvo primeiro.") end
  local p, d = t:getPosition(), DELTA[t:getDirection()] or DELTA[0]
  -- 2 passos a frente (ele ainda vai andar 1 ate a runa sair); se nao der, 1
  for _, n in ipairs({ 2, 1 }) do
    if parede(id, { x = p.x + d[1] * n, y = p.y + d[2] * n, z = p.z }) then return end
  end
end
local function sinal(n) return n > 0 and 1 or n < 0 and -1 or 0 end

Pala.titulo("Teclas rapidas", true)
Pala.tecla("teclaAlvo", "Alvo fraco", "Marca o inimigo com menos vida", function()
  local c = maisFraco()
  if c then attack(c) else Pala.aviso("Nenhum inimigo na tela.") end
end)
Pala.tecla("teclaMwFrente", "MW na frente", "Magic wall na frente do alvo, para ele nao fugir", function() naFrente(MW) end)
Pala.tecla("teclaWgFrente", "WG na frente", "Wild growth na frente do alvo", function() naFrente(WG) end)
local function mwFuga()
  local perto, dist
  for _, c in ipairs(getSpectators(false)) do
    if inimigo(c) then
      local d = getDistanceBetween(pos(), c:getPosition())
      if not dist or d < dist then perto, dist = c, d end
    end
  end
  perto = perto or alvoPlayer()
  if not perto then return Pala.aviso("Nenhum inimigo na tela.") end
  local p, e = pos(), perto:getPosition()
  parede(MW, { x = p.x + sinal(e.x - p.x), y = p.y + sinal(e.y - p.y), z = p.z })
end
Pala.tecla("teclaMwTras", "MW de fuga", "Magic wall entre voce e quem esta te perseguindo", mwFuga)
Pala.tecla("teclaPanico", "PANICO", "MW de fuga, haste, potion e cura forte, tudo de uma vez", function()
  mwFuga()
  Pala.haste()
  for _, words in ipairs(Pala.curas(true)) do if Pala.cast(words) then break end end
  Pala.usarItem(Pala.potionAtual(true))
  Pala.aviso("PANICO!", "perigo")
end)
Pala.tecla("teclaParalyze", "Paralyze", "Runa de paralyze no alvo", function()
  local t = Pala.alvo()
  if t then useWith(PARALYZE, t) Pala.grupoUsou(1, 2000) end
end)
Pala.tecla("teclaSd", "SD no alvo", "Mega SD se tiver, senao SD", function()
  local t = Pala.alvo()
  if t then Pala.useRune(itemAmount(MSD) > 0 and MSD or SD, t, itemAmount(MSD) > 0 and 2000 or 1000) end
end)
Pala.tecla("teclaSemMw", "Parar/ligar MW", "Sem MW a nave fica so no paralyze e no combo", function() Pala.trocarParede() end)
Pala.tecla("teclaIgnorar", "Ignorar alvo", "A nave larga este player e segue a hunt", function() Pala.ignorarAlvo() end)
Pala.tecla("teclaParar", "PARAR TUDO", "Para CaveBot, ida, volta, Target e follow", function() Pala.pararTudo() end)
Pala.tecla("teclaPausa", "Pausar tudo", nil, function() Pala.toggle("pausa") end)
Pala.texto("Clique, aperte a tecla. Esc apaga.", "#7d7d88")

-- ---------------------------------------------------------------- estado de pvp
macro(200, function()
  local t = alvoPlayer()
  local ultimo = Pala.ultimoPk
  Pala.emPvp = (t ~= nil or ultimo ~= nil and now - ultimo.t < 10000) and not isInPz()
end)

-- maozinha FECHADA (botao PvP do client) durante todo o modo PVP; saiu do modo, volta como estava
local maoAntes, foraDesde, maoEm = nil, nil, -1e9
function Pala.maoFechada()
  return cfg.maoFechada and (cfg.modo == "PVP" or Pala.emPvp or Pala.revidando() or Pala.alvoDoLider() ~= nil) or false
end
macro(50, function()
  if Pala.maoFechada() then
    foraDesde = nil
    if g_game.isSafeFight() and now - maoEm > 200 then
      maoEm = now
      if maoAntes == nil then maoAntes = true end
      g_game.setSafeFight(false)
    end
  elseif maoAntes ~= nil then
    foraDesde = foraDesde or now
    if now - foraDesde > 3000 then maoAntes, foraDesde = nil, nil g_game.setSafeFight(true) end
  end
end)

-- grudar no alvo
local preso
onKeyDown(function(k) if k == "Escape" then preso = nil end end)
macro(150, function()
  if not cfg.pvpTravar then preso = nil return end
  local t = alvoPlayer()
  if t then preso = t:getName() return end
  if preso and Pala.ignorado(preso) then preso = nil end
  if not preso or g_game.isAttacking() or isInPz() or Pala.revidando() then return end -- no revide quem escolhe quem bate e a nave
  local c = getPlayerByName(preso)
  if c and c:getHealthPercent() > 0 then attack(c) end
end)

macro(300, function()
  if not cfg.pvpFraco or isInPz() then return end
  local c, atual = maisFraco(), Pala.alvo()
  if not c or c == atual then return end
  -- so troca de player com 15% de diferenca, para nao ficar pulando de alvo
  if atual and atual:isPlayer() and atual:getHealthPercent() - c:getHealthPercent() < 15 then return end
  preso = c:getName()
  attack(c)
end)

-- alvo fugindo: a distancia aumentou desde a ultima olhada
local distAntes, idAntes, proxParalyze, proxMw = 0, nil, 0, 0
macro(300, function()
  local t = alvoPlayer()
  if not t or isInPz() then idAntes = nil return end
  local d = getDistanceBetween(pos(), t:getPosition())
  local fugindo = idAntes == t:getId() and d > distAntes and d >= 3
  idAntes, distAntes = t:getId(), d
  if not fugindo then return end
  if (cfg.cerco or cfg.paraEquipe) and (Pala.revidando() or cfg.cercoPvp) then return end -- o cerco em equipe cuida disso
  if cfg.pvpMwFuga and not Pala.semParede() and t:getHealthPercent() <= math.max(40, cfg.pvpFinalHp) and now >= proxMw then
    proxMw = now + 3000
    return naFrente(MW)
  end
  if cfg.pvpParalyze and now >= proxParalyze then
    proxParalyze = now + 4000
    useWith(PARALYZE, t)
    Pala.grupoUsou(1, 2000)
  end
end)

-- abates: player que morreu enquanto era meu alvo (ou ate 5s depois)
local ultimoAlvo
macro(200, function()
  local t = alvoPlayer()
  if t then ultimoAlvo = { nome = t:getName(), t = now } end
end)
function Pala.abateu(c)
  if not ultimoAlvo or ultimoAlvo.nome ~= c:getName() or now - ultimoAlvo.t > 5000 then return end
  cfg.abates = cfg.abates + 1
  Pala.arquivo("abates.txt", "abati " .. c:getName())
  if not (Pala.placarVitoria and Pala.placarVitoria(c:getName())) then Pala.conquista("ABATEU " .. c:getName():upper() .. "!") end
  playSound("/sounds/magnum.ogg")
end
macro(1000, function()
  local frags = cfg.fragsDia == os.date("%d/%m") and cfg.frags or 0
  placar:setText("Abates: " .. cfg.abates .. "   Frags hoje: " .. frags)
end)

-- ---------------------------------------------------------------- manter distancia
macro(150, function()
  if not cfg.pvpKite or isInPz() or player:isWalking() then return end
  local t = alvoPlayer()
  if not t then return end
  local p, e = pos(), t:getPosition()
  local atual = getDistanceBetween(p, e)
  if atual == cfg.pvpKiteDist or atual == cfg.pvpKiteDist + 1 then return end
  local melhor, nota
  for dir = 0, 7 do
    local n = { x = p.x + DELTA[dir][1], y = p.y + DELTA[dir][2], z = p.z }
    local tile = g_map.getTile(n)
    local cor = g_map.getMinimapColor(n)
    if tile and tile:isWalkable() and not tile:hasCreature() and not (cor >= 210 and cor <= 213) then -- nunca pisa em escada
      -- a diagonal demora 3x mais
      local s = math.abs(getDistanceBetween(n, e) - cfg.pvpKiteDist) + (dir > 3 and 0.6 or 0)
      if not nota or s < nota then melhor, nota = dir, s end
    end
  end
  if melhor and nota < math.abs(atual - cfg.pvpKiteDist) then g_game.walk(melhor, false) end
end)

-- ---------------------------------------------------------------- anti-push
macro(400, function()
  if not cfg.pvpAntiPush or isInPz() then return end
  local colado = false
  for _, c in ipairs(getSpectators(false)) do
    if inimigo(c) and getDistanceBetween(pos(), c:getPosition()) <= 1 then colado = true break end
  end
  local tile = colado and g_map.getTile(pos())
  if not tile or #tile:getItems() >= 8 then return end
  -- alterna duas moedas: iguais elas so empilham
  local topo = tile:getTopThing()
  local moeda = findItem(topo and topo:getId() == 3031 and 3035 or 3031)
  if moeda then g_game.move(moeda, pos(), 1) end
end)

-- ---------------------------------------------------------------- painel do alvo
local painel = setupUI([[
UIWidget
  anchors.bottom: parent.bottom
  anchors.horizontalCenter: parent.horizontalCenter
  margin-bottom: 70
  width: 210
  height: 54
  phantom: true
  focusable: false

  UIWidget
    id: nome
    anchors.top: parent.top
    anchors.left: parent.left
    margin-top: 5
    margin-left: 48
    width: 156
    height: 14
    font: verdana-11px-antialised
    text-align: left
    color: white
    phantom: true

  UIWidget
    id: fundo
    anchors.top: nome.bottom
    anchors.left: nome.left
    margin-top: 2
    width: 152
    height: 9
    background-color: #2a1512
    border-width: 1
    border-color: #55302a
    phantom: true

  UIWidget
    id: vida
    anchors.top: fundo.top
    anchors.left: fundo.left
    margin-top: 1
    margin-left: 1
    width: 150
    height: 7
    background-color: #4fae5b
    phantom: true

  UIWidget
    id: info
    anchors.top: fundo.bottom
    anchors.left: nome.left
    margin-top: 3
    width: 156
    height: 14
    font: verdana-11px-antialised
    text-align: left
    color: #a9a9b5
    phantom: true
]], modules.game_interface.gameMapPanel)
painel:setImageSource(Pala.img .. "alvo")
painel:setVisible(false)
local opacidade, largura = 0, 150
Pala.animar(function()
  local t = cfg.fxAlvo and not Pala.duelando and (not cfg.limpo or Pala.emPvp) and Pala.alvo() or nil
  opacidade = math.max(0, math.min(1, opacidade + (t and 0.15 or -0.1)))
  painel:setVisible(opacidade > 0)
  if opacidade == 0 then largura = 150 return end
  painel:setOpacity(opacidade)
  if not t then return end
  local hpp = t:getHealthPercent()
  largura = largura + (150 * hpp / 100 - largura) * 0.3 -- a barra desliza ate o valor
  painel.vida:setWidth(math.max(1, math.floor(largura)))
  painel.vida:setBackgroundColor(hpp > 60 and "#4fae5b" or hpp > 25 and "#d9a83a" or "#e05a4a")
  painel.nome:setText(t:getName())
  local final = cfg.pvpFinal and t:isPlayer() and hpp <= cfg.pvpFinalHp
  painel.info:setText(hpp .. "%   " .. getDistanceBetween(pos(), t:getPosition()) .. " sqm" .. (final and "   FINALIZAR!" or t:isPlayer() and "   PVP" or ""))
  painel.info:setColor(final and "#ff7a6a" or "#a9a9b5")
end)

