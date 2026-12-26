-- VISUAL DO CLIENT: troca as imagens das janelas do jogo pelas do tema ODIN.
-- Nao mexe nos arquivos do client: cada peca e reconhecida pelo tamanho da imagem original,
-- e a imagem nova tem o mesmo tamanho. Desligando a opcao, tudo volta ao original.
local PASTA = Pala.img .. "skin/"

-- largura x altura da imagem original -> nome
local FOLHAS = {
  ["174x102"] = "miniwindow", ["112x42"] = "miniwindow_buttons", ["236x207"] = "window", ["45x30"] = "window_headless",
  ["96x97"] = "panel_side", ["165x160"] = "panel_bottom", ["941x60"] = "panel_bottom2", ["43x31"] = "panel_top",
  ["22x69"] = "button", ["96x57"] = "tabbutton_square", ["91x92"] = "combobox_square", ["52x78"] = "scrollbar",
  ["90x18"] = "progressbar", ["90x10"] = "progressbarhpmana", ["68x68"] = "panel_flat", ["51x25"] = "dark_background",
  ["189x2"] = "separator_horizontal", ["2x32"] = "separator_vertical", ["12x24"] = "checkbox",
  ["24x63"] = "arrow_horizontal", ["42x36"] = "arrow_vertical",
}
local SLOTS = { slot1 = "head", slot2 = "neck", slot3 = "back", slot4 = "body", slot5 = "right-hand", slot6 = "left-hand",
  slot7 = "legs", slot8 = "feet", slot9 = "finger", slot10 = "ammo" }

-- devolve a imagem nova e a original
local function trocar(w)
  local largura, altura = w:getImageTextureWidth(), w:getImageTextureHeight()
  if not largura or largura <= 0 then return end
  local classe = w:getClassName()
  if largura == 34 and altura == 34 then
    if classe ~= "UIItem" then return end
    local slot = SLOTS[w:getId()]
    if slot then return "slot_" .. slot, "/images/game/slots/" .. slot end
    if w:getId() == "item" and w.selectable and not w:isOn() then return "actionbarslot", "/images/game/actionbarslot" end
    return "item", "/images/ui/item"
  end
  if largura == 32 and altura == 32 then
    if classe == "UITextEdit" then return "textedit", "/images/ui/textedit" end
    return
  end
  local nome = FOLHAS[largura .. "x" .. altura]
  if nome == "panel_side" and classe == "UIGameMap" then nome = "panel_map" end
  if nome then return nome, "/images/ui/" .. nome end
end

-- icones pequenos: so ganham a cor do tema
local DOURAR = { fightOffensiveBox = true, fightBalancedBox = true, fightDefensiveBox = true, chaseModeBox = true, safeFightBox = true, mountButton = true }
local function icone(w)
  if DOURAR[w:getId()] then return true end
  local pai = w:getParent()
  return pai and pai:getId() == "buttons" and w:getWidth() == 20
end

local tintadas = {} -- pecas visiveis que recebem a cor do tema
local SEM_TINTA = { progressbar = true, progressbarhpmana = true } -- vida e mana ficam com a cor delas
local function vestir(w)
  -- peca escondida tem tamanho 0; trocar a imagem agora faria ela crescer. Fica para quando aparecer
  if w:getWidth() <= 0 or w:getHeight() <= 0 then return end
  if w.tyrIcone or icone(w) then
    w.tyrIcone = true
    w:setImageColor(Pala.tintaHex())
    table.insert(tintadas, w)
  end
  if w.tyrFolha and w.tyrPasta == PASTA and w.tyrOn == w:isOn() then
    if not w.tyrTinta then return end
    table.insert(tintadas, w)
    return w:setImageColor(Pala.tintaHex())
  end
  local nova, original = trocar(w)
  if not nova then return end
  w.tyrFolha, w.tyrOn, w.tyrPasta, w.tyrTinta = original, w:isOn(), PASTA, not SEM_TINTA[nova]
  w:setImageSource(PASTA .. nova)
  if w.tyrTinta then
    table.insert(tintadas, w)
    w:setImageColor(Pala.tintaHex())
  end
  if w:getClassName() == "UIMiniWindow" or w:getClassName() == "UIWindow" then
    w.tyrTitulo = true
    w:setColor(Pala.cor("#e9d7a6"))
  end
end
local function despir(w)
  if w.tyrIcone then
    w.tyrIcone = nil
    w:setImageColor("#ffffff")
  end
  if not w.tyrFolha or w:getWidth() <= 0 or w:getHeight() <= 0 then return end
  w:setImageSource(w.tyrFolha)
  if w.tyrTinta then w:setImageColor(w:getClassName() == "UIButton" and "#dfdfdf" or "#ffffff") end
  if w:getClassName() == "UIMiniWindow" or w:getClassName() == "UIWindow" then w:setColor("#9f9f9f") end
  w.tyrFolha, w.tyrOn, w.tyrPasta, w.tyrTinta = nil, nil, nil, nil
end

-- percorre as pecas aos poucos, para nao pesar no FPS; pega tambem janelas abertas depois
local fila, espera, ultimo, antigas = {}, 0, nil, {}
local function passo(limite)
  if ultimo ~= cfg.clienteTyr then fila = {} end
  if #fila == 0 then
    if now < espera and ultimo == cfg.clienteTyr then return end
    ultimo = cfg.clienteTyr
    fila = { g_ui.getRootWidget() }
    antigas, tintadas = tintadas, {}
  end
  local n = 0
  while #fila > 0 and n < limite do
    n = n + 1
    local w = table.remove(fila)
    if not w:isDestroyed() and w:isVisible() then -- janela fechada fica para quando abrir
      -- conserta barra de rolagem escondida que tenha ficado com a largura da imagem
      if w:getClassName() == "UIScrollBar" and not w:isOn() and w:getWidth() == 52 then w:setWidth(0) end
      if w:getWidth() == 112 and w:getHeight() == 42 and w:getClassName() == "UIButton" then w:setWidth(0) w:setHeight(0) end
      if cfg.clienteTyr then vestir(w) else despir(w) end
      if w:getId() ~= "consoleBuffer" then -- as linhas do chat nao tem imagem
        for _, f in ipairs(w:getChildren()) do fila[#fila + 1] = f end
      end
    end
  end
  if #fila == 0 then espera = now + 1500 end
end
macro(50, function()
  -- desligado e nunca usado: nao faz nada. Depois de usado, continua passando para despir o que abrir
  local raiz = g_ui.getRootWidget()
  if cfg.clienteTyr then raiz.tyrUsado = true elseif not raiz.tyrUsado then return end
  passo(120)
end).palaTrava = true

-- transicao de cor, e respiracao das janelas durante o combate com player
local function pintarTodas(hex)
  for _, lista in ipairs({ antigas, tintadas }) do
    for _, w in ipairs(lista) do
      if not w:isDestroyed() then
        w:setImageColor(hex)
        if w.tyrTitulo then w:setColor(Pala.cor("#e9d7a6")) end
      end
    end
  end
end
local mexendo, quadro = false, 0
Pala.animar(function(t)
  if not cfg.clienteTyr then return end
  local _, andando = Pala.tinta()
  if andando or mexendo then pintarTodas(Pala.tintaHex()) end
  mexendo = andando
  quadro = quadro + 1
  if not andando and Pala.emPvp and cfg.autoCena and quadro % 2 == 0 then
    pintarTodas(Pala.tintaHex(0.86 + 0.14 * math.sin(t / 260)))
    mexendo = true
  end
end)

-- ---------------------------------------------------------------- brilho nas barras do topo
local topo = modules.game_interface.getTopBar and modules.game_interface.getTopBar()
local function barra(id)
  return topo and topo:recursiveGetChildById(id) or nil
end
local function brilhar(pai, atraso)
  local janela = setupUI([[
UIWidget
  anchors.fill: parent
  margin: 1
  phantom: true
  focusable: false
  clipping: true

  UIWidget
    id: luz
    anchors.top: parent.top
    anchors.left: parent.left
    margin-left: -60
    width: 60
    height: 36
    phantom: true
]], pai)
  janela.luz:setImageSource(Pala.img .. "reflexo")
  Pala.animar(function(t)
    local largura = pai:getWidth()
    local f = (t + atraso) % 4500 / 1300
    local on = cfg.clienteTyr and cfg.fxReflexo and f <= 1
    if on or janela.andando then janela.luz:setMarginLeft(on and math.floor(-60 + (largura + 60) * f) or -60) end
    janela.andando = on
  end)
  return janela
end
Pala.brilhos = {}
for i, id in ipairs({ "health", "mana" }) do
  local b = barra(id)
  if b then
    -- sobra de um carregamento anterior
    for _, f in ipairs(b:getChildren()) do if f.botWidget then f:destroy() end end
    table.insert(Pala.brilhos, brilhar(b, i * 700))
  end
end
