-- PAINEL ODIN: um unico painel na tela, arrastavel e com botao de minimizar
local LARGURA, ALTURA, TOPO = 228, 260, 36

local root = setupUI([[
UIWidget
  id: tyrPainel
  anchors.top: parent.top
  anchors.left: parent.left
  width: 228
  height: 260
  background-color: #121216ee
  draggable: true
  focusable: false
  phantom: false
]], modules.game_interface.gameMapPanel)

local conteudo = {} -- tudo que some ao minimizar

local function filho(x, y, w, h, extra, fixo)
  local widget = setupUI(string.format([[
UIWidget
  anchors.top: parent.top
  anchors.left: parent.left
  margin-left: %d
  margin-top: %d
  width: %d
  height: %d
  font: verdana-11px-antialised
%s]], x, y, w, h, extra or ""), root)
  if not fixo then table.insert(conteudo, widget) end
  return widget
end

local TEXTO = "  phantom: true\n  color: #e8e8ee\n  text-align: left\n"
local BOTAO = "  phantom: false\n  background-color: #17171b\n  border-width: 1\n  border-color: #3a3a42\n  color: #8f8f99\n  text-align: center\n"

-- topo
local titulo = filho(40, 8, 60, 20, "  phantom: true\n  color: #ffd97a\n  text-align: left\n", true)
titulo:setFont("sans-bold-16px")
titulo:setText("ODIN")
local sub = filho(88, 9, 108, 18, "  phantom: true\n  color: #c9b27a\n  text-align: right\n", true)
local minBtn = filho(203, 10, 16, 16, BOTAO, true)

-- progresso ate o reset
local txtLevel = filho(10, 41, 208, 14, TEXTO)
filho(10, 57, 208, 7, "  phantom: true\n  background-color: #26262c\n  border-width: 1\n  border-color: #3a3a42\n")
local barra = filho(11, 58, 1, 5, "  phantom: true\n  background-color: #d9a83a\n")

local alvoBarra, larguraBarra = 1, 1
Pala.animar(function() -- a barra desliza ate o valor
  if math.abs(alvoBarra - larguraBarra) < 0.5 then return end
  larguraBarra = larguraBarra + (alvoBarra - larguraBarra) * 0.12
  barra:setWidth(math.max(1, math.floor(larguraBarra)))
end)

-- numeros
local campos = {
  exp = filho(10, 69, 104, 14, TEXTO), gold = filho(118, 69, 104, 14, TEXTO),
  reset = filho(10, 85, 104, 14, TEXTO), pot = filho(118, 85, 104, 14, TEXTO),
  stamina = filho(10, 101, 104, 14, TEXTO), kills = filho(118, 101, 104, 14, TEXTO),
}
local function campo(w, nome, valor) w:setColoredText({ nome .. " ", "#8f8f99", tostring(valor), "#ffffff" }) end

-- recarga das magias
local recargas = {}
for i, r in ipairs({ { 1, "Ataque", "#e05a4a" }, { 4, "Area", "#d9a83a" }, { 2, "Cura", "#4fae5b" } }) do
  local x = 8 + (i - 1) * 72
  local nome = filho(x, 118, 68, 13, "  phantom: true\n  color: #7d7d88\n  text-align: center\n")
  nome:setText(r[2])
  filho(x, 132, 68, 5, "  phantom: true\n  background-color: #26262c\n")
  local barra = filho(x, 132, 68, 5, "  phantom: true\n  background-color: " .. r[3] .. "\n")
  table.insert(recargas, { barra = barra, grupo = r[1], nome = nome })
end
Pala.animar(function()
  if not cfg.hud or cfg.painelMin then return end
  for _, r in ipairs(recargas) do
    local f = Pala.recarga(r.grupo)
    r.barra:setWidth(math.max(1, math.floor(68 * f)))
    r.barra:setOpacity(f >= 1 and 1 or 0.55)
  end
end)

-- brilho pulsando atras da runa
local brilho = filho(0, -2, 40, 40, "  phantom: true\n", true)
Pala.vivo(function() brilho:setImageSource(Pala.i("brilho")) end)
Pala.animar(function(t)
  local ativo = CaveBot.isOn() or TargetBot.isOn() or Pala.emPvp
  brilho:setOpacity(cfg.fxBrilho and (ativo and 0.6 + 0.4 * math.sin(t / 250) or 0.25) or 0)
end)

-- botoes de ligar/desligar
local GRADE = {
  { "cura", "Cura" }, { "magias", "Magias" }, { "area", "Area" },
  { "antiRed", "Anti-red" }, { "afk", "AFK" }, { "sellall", "Vender" },
  { CaveBot, "CaveBot" }, { TargetBot, "Target" }, { "pausa", "PAUSA" },
}
local bots = {}
for i, data in ipairs(GRADE) do
  local alvo, texto = data[1], data[2]
  local coluna, linha = (i - 1) % 3, math.floor((i - 1) / 3)
  local w = filho(8 + coluna * 72, 144 + linha * 19, 68, 17, BOTAO)
  w:setText(texto)
  if type(alvo) == "string" then
    w.onClick = function() Pala.toggle(alvo) end
    Pala.switches[alvo] = Pala.switches[alvo] or {}
    table.insert(Pala.switches[alvo], w)
    Pala.refresh(alvo)
  else
    w.onClick = function()
      if alvo == CaveBot then
        if Pala.cacando() then Pala.pararCave("botao CaveBot") else alvo.setOn() if Pala.naveSair then Pala.naveSair() Pala.naveChamar() end end
      elseif alvo.isOn() then alvo.setOff() else alvo.setOn() end
    end
    table.insert(bots, { w, alvo })
  end
end

-- atalhos
for i, data in ipairs({ { "Templo", "!templo" }, { "Depositar", "!depositall" } }) do
  local w = filho(8 + (i - 1) * 72, 201, 68, 17, BOTAO)
  w:setText(data[1])
  Pala.vivo(function()
    w:setColor(Pala.cor("#ffd97a"))
    w:setBorderColor(Pala.cor("#8a6a2a"))
  end)
  w:setTooltip(data[2])
  w.onClick = function() if data[2] == "!templo" then Pala.pararCave("botao Templo") Pala.irTemplo() else say(data[2]) end end
end

do
  local w = filho(152, 201, 68, 17, BOTAO)
  w:setText("BUGMAP")
  w:setTooltip("Segure WASD para correr desviando de tudo")
  w.onClick = function() Pala.toggle("bugmap") end
  Pala.switches.bugmap = Pala.switches.bugmap or {}
  table.insert(Pala.switches.bugmap, w)
  Pala.refresh("bugmap")
end

do
  local c = filho(8, 220, 48, 17, BOTAO)
  c:setText("COMBO")
  c:setTooltip("Cada clique: todos da nave soltam SD mais a magia forte no seu alvo. Tecla: aba Nave, Teclas")
  Pala.vivo(function() c:setColor(Pala.cor("#ffd97a")) c:setBorderColor(Pala.cor("#c9a23a")) end)
  c.onClick = function() Pala.soltarCombo() end
  local m = filho(59, 220, 52, 17, BOTAO)
  m:setTooltip("Verde: a nave joga magic wall. Vermelho: MW parada, so paralyze e combo. Vale para todos os chars")
  m.onClick = function() Pala.trocarParede() end
  local i = filho(114, 220, 56, 17, BOTAO)
  i:setText("IGNORAR")
  i:setTooltip("A nave larga o player que esta atacando e segue a hunt. A lista fica na aba PVP")
  Pala.pintar(i, false)
  i.onClick = function() Pala.ignorarAlvo() end
  local antes = nil
  macro(200, function()
    local sem = Pala.semParede()
    if sem ~= antes then antes = sem m:setText(sem and "MW OFF" or "MW ON") Pala.pintar(m, true, sem) end
  end).palaTrava = true
  local w = filho(173, 220, 47, 17, BOTAO)
  w:setText("PARAR")
  w:setTooltip("PARAR TUDO: CaveBot, ida, volta, Target e follow na hora. Cura e potion continuam")
  Pala.pintar(w, true, true)
  w.onClick = Pala.pararTudo
end

-- quem cola no alvo: um clique e vale para todas as naves, de todos os PCs
do
  local rot = filho(8, 239, 42, 17, "  phantom: true\n  color: #a9a9b5\n  text-align: left\n")
  rot:setText("COLAR")
  local bs = {}
  for i, x in ipairs(Pala.COLAR) do
    local w = filho(52 + (i - 1) * 57, 239, 54, 17, BOTAO)
    w:setText(x[2]) w:setTooltip(x[3])
    w.onClick = function() Pala.colarModo(x[1]) end
    bs[x[1]] = w
  end
  local antes
  macro(200, function()
    local m = Pala.colaVale()
    if m ~= antes then antes = m for k, w in pairs(bs) do Pala.pintar(w, k == m) end end
  end).palaTrava = true
end

-- minimizar
local temaPvp = false
local function tamanho()
  local min = cfg.painelMin
  for _, w in ipairs(conteudo) do w:setVisible(not min) end
  root:setHeight(min and TOPO or ALTURA)
  root:setImageSource(min and Pala.i("painel_min") or Pala.i("painel"))
  temaPvp = false
  minBtn:setText(min and "+" or "-")
end
minBtn.onClick = function()
  cfg.painelMin = not cfg.painelMin
  tamanho()
end
Pala.vivo(tamanho)

-- arrastar
local function posicionar()
  local pai = root:getParent()
  root:setMarginLeft(math.max(0, math.min(cfg.painelX, pai:getWidth() - LARGURA)))
  root:setMarginTop(math.max(0, math.min(cfg.painelY, pai:getHeight() - TOPO)))
end
local ref
root.onDragEnter = function(_, mouse)
  ref = { x = mouse.x - root:getMarginLeft(), y = mouse.y - root:getMarginTop() }
  return true
end
root.onDragMove = function(_, mouse)
  if not ref then return false end
  cfg.painelX, cfg.painelY = mouse.x - ref.x, mouse.y - ref.y
  posicionar()
  return true
end
root.onDragLeave = function()
  ref = nil
  cfg.painelX, cfg.painelY = root:getMarginLeft(), root:getMarginTop()
  return true
end
root.onMouseRelease = function() return true end -- o clique nao passa para o mapa
posicionar()
Pala.cartoes = { root }

-- em combate com player o painel fica vermelho
Pala.animar(function()
  local quer = Pala.emPvp == true and not cfg.autoCena and not cfg.painelMin and Pala.temaAtual ~= "rubi"
  if quer ~= temaPvp then
    temaPvp = quer
    root:setImageSource(quer and Pala.img .. "painel_rubi" or cfg.painelMin and Pala.i("painel_min") or Pala.i("painel"))
  end
end)
Pala.reflexo(root, LARGURA, TOPO)

local m = macro(500, function()
  root:setVisible(cfg.hud and not cfg.limpo)
  if not cfg.hud then return end
  local s = Pala.stats
  if s.level then
    txtLevel:setColoredText({ "Level ", "#8f8f99", s.level .. " / " .. s.meta, "#ffffff" })
    alvoBarra = math.max(1, 206 * math.min(1, s.level / s.meta))
    campo(campos.exp, "Exp/h", s.porHora)
    campo(campos.gold, "Gold/h", Pala.goldHora)
    campo(campos.reset, "Reset", s.previsao)
  end
  campo(campos.pot, "Potions", Pala.quantidade(Pala.potionAtual(hppercent() <= cfg.potHp)))
  campo(campos.stamina, "Stamina", math.floor(stamina() / 60) .. "h")
  campo(campos.kills, "Kills", Pala.kills or 0)
  local pausado = Pala.pausado()
  sub:setText(pausado and "PAUSADO" or Pala.status and "AFK" or Pala.emPvp and "PVP" or ("Reset " .. cfg.resets .. "  +" .. math.min(cfg.resets, 30) * 2 .. "%"))
  sub:setColor((pausado or Pala.emPvp) and "#ff7a6a" or Pala.cor("#c9b27a"))
  for _, b in ipairs(bots) do local on = b[2].isOn() if b[2] == CaveBot then on = Pala.cacando() end Pala.pintar(b[1], on) end
end)
m.palaTrava = true -- continua atualizando durante a pausa
