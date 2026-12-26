-- ESTILO: componentes visuais da barra lateral (secoes, interruptores, sliders, itens, teclas)
Pala.switches = {}

-- os Bot* dao o mesmo visual aos modulos antigos do bot
importStyle(Pala.tingir([[
TyrLinha < UIWidget
  height: 22
  margin-top: 1
  background-color: #18181d
  color: #a9a9b5
  font: verdana-11px-antialised
  text-align: left
  text-offset: 9 0

  $hover:
    background-color: #25252d

TyrSecao < UIWidget
  height: 24
  margin-top: 5
  background-color: #2b2212
  border-width: 1
  border-color: #6e5522
  color: #ffd97a
  font: verdana-11px-antialised
  text-align: left
  text-offset: 9 0

  $hover:
    background-color: #3c3c46

TyrBotao < UIWidget
  height: 22
  margin-top: 2
  background-color: #1f1b14
  border-width: 1
  border-color: #6e5522
  color: #e9d7a6
  font: verdana-11px-antialised
  text-align: center

  $hover:
    background-color: #3c3c46

  $pressed:
    background-color: #50505c

TyrMini < UIWidget
  background-color: #26262e
  border-width: 1
  border-color: #3f3f4a
  color: #d8d8e0
  font: verdana-11px-antialised
  text-align: center

  $hover:
    background-color: #3a3a46

  $pressed:
    background-color: #50505c

BotSwitch < UIWidget
  margin-top: 2
  height: 20
  font: verdana-11px-antialised
  text-align: center
  border-width: 1

  $on:
    background-color: #1d3a24
    border-color: #4fae5b
    color: #c8f7cd

  $!on:
    background-color: #18181d
    border-color: #3a3a42
    color: #8f8f99

SmallBotSwitch < BotSwitch
  height: 17

BotButton < TyrBotao
]]))

-- tudo que entra na barra lateral fica anotado, para o organizar.lua montar as abas
Pala.pecasUI, Pala.caixasUI, Pala.botoesUI = {}, {}, {}

-- secao que abre e fecha com um clique; o estado fica salvo
function Pala.titulo(text, aberta)
  if type(cfg.secoes) ~= "table" then cfg.secoes = {} end
  if cfg.secoes[text] == nil then cfg.secoes[text] = aberta == true end
  local pai = getTab(Pala.aba)
  local head = setupUI([[
TyrSecao
  UIWidget
    id: seta
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    margin-right: 9
    width: 10
    height: 10
    phantom: true
]], pai)
  head:setText(text)
  local box = setupUI([[
Panel
  layout:
    type: verticalBox
    fit-children: true
]], pai)
  local function mostrar()
    head.seta:setImageSource(Pala.img .. (cfg.secoes[text] and "seta_on" or "seta_off"))
    box:setVisible(cfg.secoes[text])
  end
  head.onClick = function()
    cfg.secoes[text] = not cfg.secoes[text]
    mostrar()
  end
  mostrar()
  table.insert(Pala.caixasUI, { nome = text, head = head, box = box, aba = Pala.aba })
  panel = box -- os proximos componentes entram nesta secao
end

function Pala.usarAba(nome)
  Pala.aba = nome
  setDefaultTab(nome)
end

function Pala.texto(text, color)
  local w = UI.Label(text)
  w:setFont("verdana-11px-antialised")
  if color then w:setColor(color) else Pala.vivo(function() w:setColor(Pala.cor("#c9b27a")) end) end
  return w
end

-- botoes do painel da tela
function Pala.pintar(w, on, alerta)
  w.tyrSolto = true -- cor propria: o tema nao mexe
  w:setBackgroundColor(on and (alerta and "#5a1c1c" or "#1d3a24") or "#17171b")
  w:setBorderColor(on and (alerta and "#e05a4a" or "#4fae5b") or "#3a3a42")
  w:setColor(on and (alerta and "#ffc4bb" or "#c8f7cd") or "#8f8f99")
end

local linhas = {} -- widgets da barra lateral, para nao pintar como os do painel
Pala.valores = {} -- sliders e itens: chave -> funcao que rele o valor
function Pala.refresh(key)
  if Pala.valores[key] then Pala.valores[key]() end
  for _, w in ipairs(Pala.switches[key] or {}) do
    if linhas[w] then
      linhas[w]:setImageSource(Pala.img .. (cfg[key] and "sw_on" or "sw_off"))
      w:setColor(cfg[key] and "#ffffff" or "#a9a9b5")
    else
      Pala.pintar(w, cfg[key], key == "pausa")
    end
  end
end

function Pala.toggle(key)
  cfg[key] = not cfg[key]
  Pala.refresh(key)
end

function Pala.switch(key, text, tooltip)
  local w = setupUI([[
TyrLinha
  UIWidget
    id: pino
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    margin-right: 6
    width: 28
    height: 14
    phantom: true
]])
  linhas[w] = w.pino
  w:setText(text)
  w.onClick = function() Pala.toggle(key) end
  if tooltip then w:setTooltip(tooltip) end
  Pala.pecasUI["s:" .. key] = w
  Pala.switches[key] = Pala.switches[key] or {}
  table.insert(Pala.switches[key], w)
  Pala.refresh(key)
  return w
end

function Pala.botao(text, callback)
  local w = setupUI("TyrBotao")
  w:setText(text)
  w.onClick = callback
  if not Pala.botoesUI[text] then Pala.botoesUI[text] = w end
  return w
end

-- slider: clique ou arraste na barra, ou use - e +. No texto, %d e trocado pelo valor
function Pala.slider(key, text, min, max)
  local ui = setupUI([[
UIWidget
  height: 34
  margin-top: 1
  background-color: #18181d

  UIWidget
    id: nome
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    margin-top: 2
    height: 15
    font: verdana-11px-antialised
    color: #a9a9b5
    text-align: center
    phantom: true

  TyrMini
    id: menos
    anchors.left: parent.left
    anchors.bottom: parent.bottom
    margin-left: 5
    margin-bottom: 3
    width: 15
    height: 13

  TyrMini
    id: mais
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    margin-right: 5
    margin-bottom: 3
    width: 15
    height: 13

  UIWidget
    id: trilho
    anchors.left: menos.right
    anchors.right: mais.left
    anchors.bottom: parent.bottom
    margin-left: 5
    margin-right: 5
    margin-bottom: 3
    height: 13
    draggable: true

    UIWidget
      id: fundo
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      height: 5
      background-color: #33333d
      phantom: true

    UIWidget
      id: cheio
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      height: 5
      width: 1
      background-color: #d9a83a
      phantom: true

    UIWidget
      id: bolinha
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: 7
      height: 13
      background-color: #ffe3a0
      border-width: 1
      border-color: #7a5c1e
      phantom: true
]])
  ui.menos:setText("-")
  ui.mais:setText("+")
  local trilho = ui.trilho
  local function desenhar()
    local x = math.floor(math.max(1, trilho:getWidth() - 7) * (cfg[key] - min) / (max - min))
    trilho.cheio:setWidth(math.max(1, x))
    trilho.bolinha:setMarginLeft(x)
  end
  local function mudar(v)
    cfg[key] = math.max(min, math.min(max, math.floor(v + 0.5)))
    ui.nome:setText((text:gsub("%%d", tostring(cfg[key]))))
    desenhar()
  end
  local function peloMouse(mouse)
    mudar(min + (mouse.x - trilho:getX() - 3) / math.max(1, trilho:getWidth() - 7) * (max - min))
  end
  mudar(cfg[key])
  Pala.valores[key] = function() mudar(cfg[key]) end
  ui.menos.onClick = function() mudar(cfg[key] - 1) end
  ui.mais.onClick = function() mudar(cfg[key] + 1) end
  trilho.onMousePress = function(_, mouse, button)
    if button == 1 then peloMouse(mouse) end
    return false -- deixa o client iniciar o arraste
  end
  trilho.onDragEnter = function() return true end
  trilho.onDragMove = function(_, mouse) peloMouse(mouse) return true end
  trilho.onGeometryChange = function() desenhar() end
  Pala.pecasUI["k:" .. key] = ui
  return ui
end

-- dois quadrados de item, cada um com o nome embaixo
function Pala.itens(key1, key2, nome1, nome2)
  local ui = setupUI([[
UIWidget
  height: 56
  margin-top: 1
  background-color: #18181d

  UIWidget
    id: nome1
    anchors.left: parent.left
    anchors.right: parent.horizontalCenter
    anchors.bottom: parent.bottom
    height: 17
    font: verdana-11px-antialised
    color: #a9a9b5
    text-align: center

  UIWidget
    id: nome2
    anchors.left: parent.horizontalCenter
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: 17
    font: verdana-11px-antialised
    color: #a9a9b5
    text-align: center

  BotItem
    id: item1
    anchors.top: parent.top
    anchors.horizontalCenter: nome1.horizontalCenter
    margin-top: 4

  BotItem
    id: item2
    anchors.top: parent.top
    anchors.horizontalCenter: nome2.horizontalCenter
    margin-top: 4
]])
  ui.nome1:setText(nome1)
  ui.nome2:setText(nome2)
  for i, key in ipairs({ key1, key2 }) do
    local w = ui["item" .. i]
    if cfg[key] > 0 then w:setItemId(cfg[key]) end
    w.onItemChange = function(widget) cfg[key] = widget:getItemId() end
    Pala.valores[key] = function() w:setItemId(cfg[key]) end
  end
  Pala.pecasUI["i:" .. key1] = ui
  return ui
end

-- lista de itens arrastados
function Pala.listaItens(key)
  local w = UI.Container(function(_, items)
    cfg[key] = {}
    for _, item in ipairs(items) do table.insert(cfg[key], item.id) end
  end, true)
  w:setHeight(72)
  local items = {}
  for _, id in ipairs(cfg[key]) do table.insert(items, { id = id, count = 1 }) end
  w:setItems(items)
  return w
end

-- teclas: clique no botao e aperte a tecla. Esc apaga. Param com tudo pausado (castle)
local acoes, capturando = {}, nil
function Pala.tecla(key, text, tooltip, acao)
  local w = setupUI([[
TyrLinha
  TyrMini
    id: tecla
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    margin-right: 5
    width: 56
    height: 16
]])
  w:setText(text)
  if tooltip then w:setTooltip(tooltip) end
  local function mostrar() w.tecla:setText(cfg[key] ~= "" and cfg[key] or "---") end
  mostrar()
  w.tecla.onClick = function()
    if capturando then capturando.mostrar() end
    capturando = { key = key, mostrar = mostrar }
    w.tecla:setText("aperte")
  end
  acoes[key] = acao
  Pala.pecasUI["t:" .. key] = w
end

onKeyDown(function(k)
  if capturando then
    local c = capturando
    capturando = nil
    cfg[c.key] = k == "Escape" and "" or k
    return c.mostrar()
  end
  for key, acao in pairs(acoes) do
    if cfg[key] ~= "" and cfg[key] == k and (key == "teclaPausa" or not Pala.pausado()) then acao() end
  end
end)
