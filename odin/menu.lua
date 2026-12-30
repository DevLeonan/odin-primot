-- MENU ODIN: um botao na tela, em cima do painel, que diz o que o bot esta fazendo agora. Clicou, abre tudo que se usa, separado por cor.
-- VERDE = hunt, VERMELHO = briga, AZUL = nave e amigos, DOURADO = gold. O menu some sozinho depois do clique, para nao poluir a tela.
local raizUI = g_ui.getRootWidget()
for _, w in ipairs(raizUI:getChildren()) do if w:getId() == "odinMenu" then w:destroy() end end -- sobra de quando o bot recarregou

-- ---------------------------------------------------------------- o que estou fazendo
local function bonito(h) return h and (Pala.nomeDaHunt and Pala.nomeDaHunt(h) or h) or "?" end
function Pala.fazendo() -- texto, cor
  local cave = storage._configs.cavebot_configs.selected
  if hppercent() <= 0 then return "Morto, renascendo", "#ff7a6a" end
  if Pala.revidando() then return "Brigando: " .. tostring(Pala.focoPk()), "#ff7a6a" end
  local n = Pala.cacaInfo()
  if n then return "Atras de " .. n, "#ff9a8a" end
  if Pala.bossando() then return Pala.bossTexto(), "#ffb84d" end
  if Pala.comprandoStamina() then return "Comprando stamina", "#ffd97a" end
  if Pala.questTexto() then return Pala.questTexto(), "#ffd97a" end
  if Pala.cofreTexto() then return Pala.cofreTexto(), "#ffd97a" end
  if Pala.naveMC() then return "Na nave, segue o lider", "#8fc7ff" end
  if Pala.medindo() then return "Testando " .. bonito(cave), "#ffd97a" end
  if Pala.voltando() then return "Voltando ao templo", "#ffd97a" end
  if Pala.indo() then return "Indo para " .. bonito(cave), "#ffd97a" end
  if CaveBot.isOn() then return "Cacando: " .. bonito(cave), "#8fe39a" end
  return "PARADO", "#ff5a48"
end
local function motivo()
  if Pala.voltando() and Pala.motivoVolta then return Pala.motivoVolta() end
  local t, _ = Pala.fazendo()
  if t == "PARADO" then return cfg.motivoParada and "motivo: " .. cfg.motivoParada or "clique e use IR CACAR" end
end

-- ---------------------------------------------------------------- gold de todos os chars
local function curto(v) return v >= 1e6 and string.format("%.1fkk", v / 1e6) or v >= 1e3 and string.format("%.0fk", v / 1e3) or tostring(v) end
local function bancos()
  local l, total, hoje = {}, 0, 0
  local function por(nome, b, voc)
    local g = b and tonumber(b.gold)
    table.insert(l, { nome = nome, gold = g, stam = b and b.stam, voc = voc })
    if g then total = total + g hoje = hoje + (tonumber(b.ini) and g - b.ini or 0) end
  end
  por(player:getName(), Pala.bancoEstado(), cfg.voc)
  for _, s in ipairs(Pala.meusChars()) do if s.nome ~= player:getName() then por(s.nome, s.banco, s.voc) end end
  return l, total, hoje
end

-- ---------------------------------------------------------------- a janela
local W, H, CW = 780, 578, 184
local win = setupUI(string.format([[
UIWidget
  id: odinMenu
  anchors.horizontalCenter: parent.horizontalCenter
  anchors.verticalCenter: parent.verticalCenter
  width: %d
  height: %d
  background-color: #0d0d12f5
  border-width: 1
  border-color: #8a6a2a
  focusable: true
  phantom: false
]], W, H), raizUI)
win:setVisible(false)
win.onMouseRelease = function() return true end
local function peca(x, y, w, h, extra, tipo)
  return setupUI(string.format([[
%s
  anchors.top: parent.top
  anchors.left: parent.left
  margin-left: %d
  margin-top: %d
  width: %d
  height: %d
  font: verdana-11px-antialised
%s]], tipo or "UIWidget", x, y, w, h, extra or ""), win)
end
local FIXO = "  phantom: true\n"
local tit = peca(16, 10, 200, 22, FIXO .. "  text-align: left\n  color: #ffd97a\n")
tit:setFont("sans-bold-16px") tit:setText("MENU ODIN")
local agora = peca(150, 11, 560, 18, FIXO .. "  text-align: left\n  color: #ffffff\n")
local X = peca(W - 36, 8, 26, 24, "  background-color: #7a1f19\n  border-width: 1\n  border-color: #e05a4a\n  color: #ffffff\n  text-align: center\n")
X:setText("X")
local legenda = peca(16, H - 24, W - 32, 16, FIXO .. "  text-align: center\n  color: #7d7d88\n")
legenda:setText("Verde: ligado     Cinza: desligado     Dourado: faz na hora     >>  abre as opcoes na barra da esquerda")

local vivos = {} -- funcoes que atualizam os textos e as cores enquanto o menu esta aberto
local function fechar() win:setVisible(false) end
local function atualizar() for _, f in ipairs(vivos) do f() end end
X.onClick = fechar

local function coluna(i, titulo, cor, escuro)
  local c = { x = 12 + (i - 1) * (CW + 7), y = 40 }
  local t = peca(c.x, c.y, CW, 28, FIXO .. "  background-color: " .. escuro .. "\n  border-width: 1\n  border-color: " .. cor .. "\n  text-align: center\n  color: " .. cor .. "\n")
  t:setFont("sans-bold-16px") t:setText(titulo)
  c.y = c.y + 34
  local BASE = "  border-width: 1\n  text-align: center\n"
  function c.botao(h, extra) local w = peca(c.x, c.y, CW, h or 26, BASE .. (extra or "")) c.y = c.y + (h or 26) + 4 return w end
  -- faz na hora
  function c.acao(texto, f, dica, perigo, fica)
    local w = c.botao()
    w:setBackgroundColor(perigo and "#4a1512" or "#241c0c") w:setBorderColor(perigo and "#e05a4a" or "#a07c30") w:setColor(perigo and "#ffc4bb" or "#ffd97a")
    if type(texto) == "function" then table.insert(vivos, function() w:setText(texto()) end) else w:setText(texto) end
    if dica then w:setTooltip(dica) end
    w.onClick = function() f() if fica then atualizar() else fechar() end end
    return w
  end
  -- liga e desliga
  function c.liga(key, texto, dica)
    local w = c.botao(24)
    local function pinta() Pala.pintar(w, cfg[key] == true) w:setText(texto) end
    table.insert(vivos, pinta)
    if dica then w:setTooltip(dica) end
    w.onClick = function() Pala.toggle(key) pinta() saveConfig() end
    return w
  end
  -- leva ate o lugar certo da barra da esquerda, e o titulo de la pisca
  function c.ir(texto, aba, grupo, dica)
    local w = c.botao(24)
    w:setBackgroundColor("#15151b") w:setBorderColor(cor) w:setColor("#e8e8ee")
    w:setText(texto .. "  >>")
    if dica then w:setTooltip(dica) end
    w.onClick = function() fechar() Pala.irPara(aba, grupo) end
    return w
  end
  function c.texto(h, cor2) local w = peca(c.x, c.y, CW, h, FIXO .. "  text-align: left\n  color: " .. (cor2 or "#d8d8e0") .. "\n") c.y = c.y + h + 4 return w end
  return c
end
-- aperta um botao que ja existe na barra da esquerda
local function aperta(nome) return function() local b = Pala.botoesUI[nome] if b and b.onClick then b.onClick(b) end end end

-- HUNT
local c = coluna(1, "HUNT", "#5fd070", "#12301a")
c.acao(function() return Pala.cacando() and "PARAR DE CACAR" or "IR CACAR" end, function()
  if Pala.naveMC() then return Pala.aviso("Este char segue o lider. Use o menu do lider.") end
  if Pala.cacando() then return Pala.pararCave("menu") end
  CaveBot.setOn() TargetBot.setOn()
  if Pala.naveSair then Pala.naveSair() Pala.naveChamar() end
end, "Liga a hunt escolhida, do lugar onde voce estiver")
c.acao("VOLTAR AO TEMPLO", function() Pala.pararCave("botao Templo") Pala.irTemplo() end, "Para a hunt e usa !templo assim que sair da luta")
do
  local y = c.y
  local rot = peca(c.x, y, CW, 14, FIXO .. "  text-align: center\n  color: #a9a9b5\n") rot:setText("A hunt deve dar mais:")
  local bs = {}
  for i, x in ipairs({ { "exp", "EXP" }, { "gold", "GOLD" }, { "meio", "MEIO" } }) do
    local w = peca(c.x + (i - 1) * 62, y + 16, 60, 24, "  border-width: 1\n  text-align: center\n")
    w:setText(x[2])
    w.onClick = function() Pala.mudarFoco(x[1]) atualizar() end
    bs[x[1]] = w
  end
  table.insert(vivos, function() for k, w in pairs(bs) do Pala.pintar(w, cfg.focoHunt == k) end end)
  c.y = y + 46
end
do -- como cacar: a mesma escolha da aba Cave
  local y, bs = c.y, {}
  for i, x in ipairs({ { "correndo", "CORRER", "Faz a rota sem parar, jogando magia e batendo de passagem" }, { "lurando", "LURAR", "Junta os bichos, para, mata e segue. Quantos: aba Cave, Como cacar" }, { "parado", "PARAR", "Para no primeiro bicho e mata todos" } }) do
    local w = peca(c.x + (i - 1) * 62, y, 60, 24, "  border-width: 1\n  text-align: center\n")
    w:setText(x[2]) w:setTooltip(x[3])
    w.onClick = function() Pala.mudarJeito(x[1]) atualizar() end
    bs[x[1]] = w
  end
  table.insert(vivos, function() for k, w in pairs(bs) do Pala.pintar(w, cfg.huntJeito == k) end end)
  c.y = y + 28
end
c.liga("autoCave", "Melhor hunt sozinho", "O bot escolhe e troca de hunt conforme o seu level")
do -- modo task: comeca desligado
  local w = c.botao(24)
  w:setTooltip("Vai nas hunts que fecham mais rapido as tasks que faltam. As opcoes ficam na barra da esquerda: Cave, Modo task")
  table.insert(vivos, function() Pala.pintar(w, cfg.modoTask == true) w:setText(cfg.modoTask and "MODO TASK: LIGADO" or "MODO TASK: DESLIGADO") end)
  w.onClick = function() Pala.mudarModoTask() atualizar() end
end
do -- morreu X vezes para o mesmo player: ignora ele por 1 hora e segue upando
  local w, op = c.botao(24), { [0] = 1, 2, 3, 5, 5, 10 }
  w:setTooltip("Morreu esse tanto de vezes para o MESMO player: ignora ele por 1 hora e segue upando em outra hunt. Contra os outros continua ajudando. Se VOCE abrir PK nele, todos vao mesmo assim. Cada clique muda o numero")
  table.insert(vivos, function()
    local m, n, ig = cfg.limiteMortes, Pala.limiteConta(), Pala.limiteIgnorados()
    Pala.pintar(w, m > 0)
    w:setText(m == 0 and "SEM LIMITE DE MORTES" or ig[1] and "IGNORANDO " .. ig[1]:sub(1, 14) .. (#ig > 1 and " +" .. #ig - 1 or "") or "LIMITE: " .. m .. " MORTE" .. (m > 1 and "S" or "") .. (n > 0 and "  (" .. n .. ")" or ""))
  end)
  w.onClick = function() cfg.limiteMortes = op[cfg.limiteMortes] or 0 Pala.refresh("limiteMortes") atualizar() saveConfig() end
end
c.acao(function() return Pala.bossando() and "PARAR OS BOSSES" or Pala.bossResumo and Pala.bossResumo() or "BOSSES" end, function() if Pala.bossAgora then Pala.bossAgora() end end, "A nave se separa, cada char faz os seus bosses do mais fraco ao mais forte e todos voltam para a hunt. Sozinho ele ja vai quando as 12 h acabam")
c.acao("ESPERA DOS BOSSES E MISSAO", function() Pala.abrirBosses() end, "Quanto falta para cada boss e a missao diaria, um char do lado do outro")
c.liga("diariaOn", "Missao diaria primeiro", "A hunt e a da missao diaria enquanto algum char da nave nao terminar. Paga boss coin")
c.liga("evitarCheia", "Fugir de hunt cheia")
c.acao(function() return "NAO QUERO " .. Pala.nomeDaHunt(storage._configs.cavebot_configs.selected):upper():sub(1, 16) end, function() Pala.huntRecusar() end, "Este char sai daqui e nunca mais caca sozinho nesta hunt. Para liberar de novo, escolha a hunt na mao em Escolher a hunt")
c.ir("Escolher a hunt", "Cave", "Escolher a hunt")
c.ir("Ver as tasks", "Cave", "Modo task")
c.acao("TESTAR HUNTS NOVAS", function() Pala.testarHunts() end, "Vai nas hunts que ainda nao conhece e mede exp e gold")
c.acao("PARAR TUDO", Pala.pararTudo, "Para CaveBot, ida, volta, Target e follow. Cura e potion continuam", true)

-- PVP
c = coluna(2, "BRIGA", "#ff7a6a", "#3a1512")
do -- vale para todas as naves, de todos os PCs
  local y, bs = c.y, {}
  local rot = peca(c.x, y, CW, 14, FIXO .. "  text-align: center\n  color: #a9a9b5\n") rot:setText("Quem cola no alvo:")
  for i, x in ipairs(Pala.COLAR) do
    local w = peca(c.x + (i - 1) * 62, y + 16, 60, 24, "  border-width: 1\n  text-align: center\n")
    w:setText(x[2]) w:setTooltip(x[3])
    w.onClick = function() Pala.colarModo(x[1]) atualizar() end
    bs[x[1]] = w
  end
  table.insert(vivos, function() for k, w in pairs(bs) do Pala.pintar(w, Pala.colaVale() == k) end end)
  c.y = y + 44
end
local nick = ""
do
  local rot = peca(c.x, c.y, CW, 14, FIXO .. "  text-align: center\n  color: #a9a9b5\n") rot:setText("Escreva o nick do player:")
  local caixa = peca(c.x, c.y + 16, CW, 24, "  layout:\n    type: verticalBox\n", "Panel")
  local campo = UI.TextEdit("", function(_, t) nick = t end, caixa)
  local function pega() local n = nick:gsub("^%s+", ""):gsub("%s+$", "") if #n < 2 then Pala.aviso("Escreva o nick primeiro.") return end return n end
  local function trio(i, texto, dica, bg, bd, cr, f)
    local w = peca(c.x + (i - 1) * 62, c.y + 44, 60, 26, "  border-width: 1\n  text-align: center\n")
    w:setBackgroundColor(bg) w:setBorderColor(bd) w:setColor(cr) w:setText(texto) w:setTooltip(dica)
    w.onClick = function() local n = pega() if n then f(n) campo:setText("") nick = "" fechar() end end
  end
  trio(1, "CACAR", "Procura com exiva, vai ate a hunt dele e ataca", "#4a1512", "#e05a4a", "#ffc4bb", function(n) Pala.cacarPlayer(n) end)
  trio(2, "ALIADO", "Nunca atacar este player", "#1d3a24", "#4fae5b", "#c8f7cd", function(n) Pala.porNaLista("aliados", n) end)
  trio(3, "IGNORAR", "Larga este player por um tempo", "#26262e", "#5a5a66", "#d8d8e0", function(n) Pala.ignorarAlvo(n) end)
  c.y = c.y + 76
end
c.acao(function() return Pala.cacaInfo() and "PARAR A CACA" or "LARGAR O ALVO" end, function() if Pala.cacaInfo() then Pala.pararCaca() else Pala.ignorarAlvo() end end, "Solta quem a nave esta atacando e volta para a hunt")
c.acao(function() return Pala.semParede() and "LIGAR MW" or "PARAR MW" end, function() Pala.trocarParede() end, "A nave para ou volta a jogar magic wall", nil, true)
c.liga("eRing", "ENERGY RING", "Na briga poe e tira o anel sozinho, na melhor porcentagem da vocacao deste char. Mago: entra no lugar do utamo")
c.liga("revide", "Revidar PK", "Quem bater primeiro com caveira leva a nave toda")
c.liga("cacaSemCaveira", "Bater sem caveira", "CUIDADO: voce pega caveira")
c.liga("abrirJunto", "Abrir PK junto", "Um PC ligado abriu PK: os chars daqui vao e batem no mesmo alvo, mesmo sem caveira. CUIDADO: pegam caveira")
c.liga("radar", "Radar de players")
c.liga("rivaisHud", "Cartao dos rivais")
c.ir("Todas de PVP", "PVP", "Revidar PK")

-- NAVE
c = coluna(3, "NAVE E AMIGOS", "#7ab9ff", "#12243a")
c.acao(function() local b = Pala.botoesUI["SOU O LIDER"] return b and b:getText() or "SOU O LIDER" end, aperta("SOU O LIDER"), "Clique no char que voce vai controlar. Os outros seguem")
c.acao(function() return Pala.naveSolo() and "JUNTAR A NAVE" or "CADA UM NA SUA" end, function() Pala.naveCadaUm() end, "Sem nave: cada char caca a propria missao ou task. No PvP vao todos")
c.acao(function() return Pala.questBotao() end, function() Pala.questClique() end, "Todas as naves, de todos os PCs ligados, vao ao templo, entram numa party so e seguem o seu Knight em fila. Voce dirige o Knight na mao. Clique de novo para acabar", nil, true)
c.acao("CHAMAR OS MCs", aperta("CHAMAR MCs DE VOLTA"), "Todos voltam a seguir o lider")
c.acao("COMBO NO ALVO", function() Pala.soltarCombo() end, "Todos soltam o golpe mais forte juntos")
c.acao("LOGAR TODOS", aperta("LOGAR TODOS"), "Entra com os outros chars que ja estao na tela de login")
c.liga("exeta", "Knight: exeta res", "O Knight chama os bichos colados nele sempre que a magia recarrega. Se tiver bicho num mago, ele vai ate la e chama")
c.liga("naveAceita", "Este char participa")
c.ir("NAVES COM OUTRO PC", "Party", nil, "Todos da party, seus e dos amigos, em uma ou duas naves")
c.ir("Cadastrar nick do amigo", "Party", "Cadastrar nick do amigo")
c.ir("Escolher quem entra", "Nave", "Quem entra")
c.ir("Duas naves", "Nave", "Duas naves", "Divide os seus chars em duas naves, cada uma numa hunt")
c.ir("Quem bate no player", "Nave", "Quem bate no player")
c.ir("Como a nave age", "Nave", "Como a nave age")

-- GOLD
c = coluna(4, "GOLD E LOOT", "#ffd97a", "#33270f")
local totalT = c.texto(18, "#ffd97a") totalT:setFont("sans-bold-16px")
local lista = c.texto(62)
table.insert(vivos, function()
  local l, total, hoje = bancos()
  totalT:setText(total > 0 and "Total " .. curto(total) or "Vendo os saldos")
  local t = {}
  for i = 1, math.min(4, #l) do
    local n = l[i].nome
    t[i] = (#n > 11 and n:sub(1, 10) .. "." or n) .. "  " .. (l[i].gold and curto(l[i].gold) or "?") .. ((l[i].stam or 0) > 0 and "  +" .. l[i].stam .. " stamina" or "")
  end
  lista:setText(table.concat(t, "\n"))
end)
if Pala.recompensaBotao then c.acao(function() return Pala.recompensaBotao() end, function() Pala.recompensaClique() end, "Uma vez por dia cada char clica no aparelho Recompensa Diaria do templo", nil, true) end
if Pala.cofreBotao then c.acao(function() return Pala.cofreBotao() end, function() Pala.cofreClique() end, "Acabou os bosses ou a missao diaria: o char encontra no templo quem guarda e passa as boss coins por trade. So aceita se tudo conferir", nil, true) end
c.liga("staminaAuto", "Comprar stamina", "So abaixo do limite, uma por vez, e usa as guardadas antes de comprar")
c.liga("sellall", "Vender loot")
c.liga("lootAuto", "Pegar so o que vende")
c.liga("lootJogar", "Jogar lixo fora", "O que o !sellall nao compra vai para o chao, tambem o das mochilas de dentro")
c.acao("LIMPAR MOCHILAS", function() Pala.faxinaAgora() end, "Abre as mochilas de dentro, joga fora o que nao vende e fecha")
c.acao("DEPOSITAR", function() say("!depositall") end)
c.ir("Mais de loot", "Util", "Vender e guardar")

table.insert(vivos, 1, function()
  local t, cor = Pala.fazendo()
  local m = motivo()
  agora:setText("AGORA: " .. t .. (m and "   (" .. m .. ")" or ""))
  agora:setColor(cor)
end)

function Pala.abrirMenu()
  if win:isVisible() then return fechar() end
  Pala.pedirSaldo()
  atualizar()
  win:setVisible(true)
  win:raise()
  win:focus()
end

onKeyDown(function(k) if k == "Escape" and win:isVisible() then fechar() end end)

-- ---------------------------------------------------------------- vai ate uma opcao da barra da esquerda e pisca o titulo dela
local pisca -- { w, ate }
function Pala.irPara(aba, grupo)
  local tabs = modules.game_bot.contentsPanel.botTabs
  pcall(function() tabs:selectTab(tabs:getTab(aba)) end)
  local head = Pala.gruposUI and Pala.gruposUI[aba] and Pala.gruposUI[aba](grupo)
  if head then
    if pisca then pisca.w:setBorderWidth(1) pisca.w:setBorderColor(pisca.cor) end
    pisca = { w = head, ate = now + 5000, cor = Pala.cor and Pala.cor("#6e5522") or "#6e5522" }
  end
end
Pala.animar(function(t)
  if not pisca then return end
  if now > pisca.ate then pisca.w:setBorderWidth(1) pisca.w:setBorderColor(pisca.cor) pisca = nil return end
  local on = math.floor(t / 250) % 2 == 0
  pisca.w:setBorderWidth(2)
  pisca.w:setBorderColor(on and "#ffffff" or "#ffd97a")
end)

-- ---------------------------------------------------------------- o botao na tela
local mapa = modules.game_interface.gameMapPanel
local b = setupUI([[
UIWidget
  anchors.top: parent.top
  anchors.left: parent.left
  width: 228
  height: 40
  background-color: #1a140aee
  border-width: 1
  border-color: #8a6a2a
  focusable: false
  phantom: false

  UIWidget
    id: nome
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.bottom: parent.bottom
    width: 66
    background-color: #33270f
    text-align: center
    color: #ffd97a
    phantom: true

  UIWidget
    id: um
    anchors.top: parent.top
    anchors.left: nome.right
    margin-top: 4
    margin-left: 8
    width: 150
    height: 14
    font: verdana-11px-antialised
    text-align: left
    phantom: true

  UIWidget
    id: dois
    anchors.top: um.bottom
    anchors.left: nome.right
    margin-top: 2
    margin-left: 8
    width: 150
    height: 14
    font: verdana-11px-antialised
    text-align: left
    color: #a9a9b5
    phantom: true
]], mapa)
b.nome:setFont("sans-bold-16px")
b.nome:setText("MENU")
b:setTooltip("Abre tudo do ODIN: hunt, briga, nave e gold")
b.onClick = function() Pala.abrirMenu() end
b.onMouseRelease = function() return true end
local parado = false
local function cabe(t, n) return #t > n and t:sub(1, n - 1) .. "." or t end
macro(300, function()
  local p = Pala.cartoes[1]
  b:setVisible(cfg.hud and not cfg.limpo)
  local y = p:getMarginTop() - 44
  b:setMarginLeft(p:getMarginLeft())
  b:setMarginTop(y >= 0 and y or p:getMarginTop() + p:getHeight() + 4)
  local t, cor = Pala.fazendo()
  parado = t == "PARADO"
  b.um:setText(cabe(t, 24)) b.um:setColor(cor)
  local m = motivo()
  if not m then local _, total = bancos() m = total > 0 and "Gold total: " .. curto(total) or "clique para abrir" end
  b.dois:setText(cabe(m, 25))
  if win:isVisible() then atualizar() end
end).palaTrava = true
Pala.animar(function(t)
  if parado then b:setBorderColor(math.floor(t / 400) % 2 == 0 and "#ff5a48" or "#5a1c1c") else b:setBorderColor(math.floor(t / 900) % 2 == 0 and "#ffd97a" or "#8a6a2a") end
end)
