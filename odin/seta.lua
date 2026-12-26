-- SETAS DO EXIVA: a resposta do exiva vira setas no mapa do jogo, saindo do seu char para o lado onde o player esta.
-- Vale para qualquer exiva, o seu na mao ou o da caca. Vermelho: perto. Laranja: longe. Azul: muito longe.
if cfg.setaExiva == nil then cfg.setaExiva = true end
local mapa = modules.game_interface.gameMapPanel
local LADO = {
  ["north"] = { "n", 0, -1 }, ["north-east"] = { "ne", 0.71, -0.71 }, ["east"] = { "e", 1, 0 }, ["south-east"] = { "se", 0.71, 0.71 },
  ["south"] = { "s", 0, 1 }, ["south-west"] = { "so", -0.71, 0.71 }, ["west"] = { "o", -1, 0 }, ["north-west"] = { "no", -0.71, -0.71 },
}
local DURA = 8000

local function peca(tipo, w, h, extra, pai)
  local o = setupUI(string.format([[
%s
  anchors.top: parent.top
  anchors.left: parent.left
  width: %d
  height: %d
  phantom: true
  focusable: false
%s]], tipo, w, h, extra or ""), pai or mapa)
  o:setVisible(false)
  return o
end
local setas = {}
for i = 1, 3 do setas[i] = peca("UIWidget", 48, 48) end
local placa = peca("UIWidget", 150, 32, "  background-color: #0b0b10c0\n  font: verdana-11px-antialised\n  text-align: center\n  color: #ffffff\n")
-- a mesma direcao no minimapa, uma seta so
local mini, miniPai
pcall(function()
  miniPai = modules.game_minimap.minimapWidget
  if miniPai then mini = peca("UIWidget", 24, 24, nil, miniPai) end
end)

local atual -- { nome, lado, cor, t, texto }
local function esconder()
  for _, s in ipairs(setas) do s:setVisible(false) end
  placa:setVisible(false)
  if mini then mini:setVisible(false) end
end
function Pala.setaExiva(nome, texto)
  if not cfg.setaExiva then return false end
  local l = texto:lower()
  local lado = LADO[l:match("to the ([%a%-]+)") or ""]
  local cor, dist
  if l:find("very far") then cor, dist = "#6fc3ff", "muito longe"
  elseif l:find("far to the") then cor, dist = "#ffb347", "longe"
  elseif lado or l:find("next to you") or l:find("above you") or l:find("below you") then cor, dist = "#ff5a48", lado and "perto" or "do seu lado"
  else return false end
  if l:find("higher level") or l:find("above you") then dist = "andar de cima" elseif l:find("lower level") or l:find("below you") then dist = "andar de baixo" end
  atual = { nome = nome, lado = lado, cor = cor, t = now }
  for _, s in ipairs(setas) do
    if lado then s:setImageSource(Pala.img .. "exiva_" .. lado[1]) s:setImageColor(cor) end
    s:setOpacity(0)
    s:setVisible(lado ~= nil)
  end
  placa:setText(nome .. "\n" .. dist)
  placa:setColor(cor)
  placa:setWidth(math.max(96, #nome * 7 + 22))
  placa:setVisible(true)
  if mini and lado then
    mini:setImageSource(Pala.img .. "exiva_" .. lado[1])
    mini:setImageColor(cor)
  end
  if mini then mini:setVisible(lado ~= nil) end
  return true
end
onTextMessage(function(_, t)
  local nome, resto = t:match("^(.-) is (.+)$")
  if not nome or #nome < 2 or #nome > 30 then return end
  if resto:find("^standing next to you") or resto:find("^above you") or resto:find("^below you") or resto:find("^to the ") or resto:find("^far to the ")
    or resto:find("^very far to the ") or resto:find("^on a %a+ level to the ") then Pala.setaExiva(nome, resto) end
end)

Pala.animar(function(t)
  if not atual then return end
  local idade = now - atual.t
  if idade > DURA or not cfg.setaExiva then atual = nil return esconder() end
  local c = getPlayerByName(atual.nome)
  if c and c:getPosition() and c:getPosition().z == posz() then atual = nil return esconder() end -- ja esta na tela: a seta so atrapalharia
  local some = idade > DURA - 1200 and (DURA - idade) / 1200 or 1
  local mx, my = mapa:getWidth() / 2, mapa:getHeight() / 2
  local sqm = mapa:getHeight() / 11
  local v = atual.lado
  if v then
    for i, s in ipairs(setas) do
      local r = sqm * (1.2 + i * 0.62) + 4 * math.sin(t / 160)
      s:setMarginLeft(math.floor(mx + v[2] * r - 24))
      s:setMarginTop(math.floor(my + v[3] * r - 24))
      s:setOpacity(some * (0.62 + 0.38 * math.max(0, math.sin(t / 160 - i * 0.9)))) -- acende de dentro para fora
    end
  end
  local r = v and sqm * 3.6 or sqm * 1.3
  local larg = placa:getWidth()
  local x = mx + (v and v[2] * (r + larg / 2 - 20) or 0) - larg / 2
  local y = my + (v and v[3] or -1) * r - 16
  placa:setMarginLeft(math.floor(math.max(4, math.min(mx * 2 - larg - 4, x))))
  placa:setMarginTop(math.floor(math.max(4, math.min(my * 2 - 36, y))))
  placa:setOpacity(some)
  if mini and v then
    mini:setMarginLeft(math.floor(miniPai:getWidth() / 2 + v[2] * 26 - 12))
    mini:setMarginTop(math.floor(miniPai:getHeight() / 2 + v[3] * 26 - 12))
    mini:setOpacity(some * (0.6 + 0.4 * math.sin(t / 160)))
  end
end)
