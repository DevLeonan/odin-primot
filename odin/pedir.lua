-- JANELA DE ACEITAR (30/12): o dono chamou a quest, os outros PCs receberam em 1 s e ninguem viu o botao dentro do menu: ele ficou esperando 3 minutos.
-- Agora o pedido aparece sozinho no meio da tela, em todos os chars daquele PC, com ACEITAR e AGORA NAO. No Knight aparece quem esta faltando
local mapa = modules.game_interface.gameMapPanel
local W, H = 400, 104
local win = setupUI(string.format([[
UIWidget
  id: odinPedir
  anchors.horizontalCenter: parent.horizontalCenter
  anchors.top: parent.top
  margin-top: 90
  width: %d
  height: %d
  background-color: #0d0d12f0
  border-width: 2
  border-color: #ffd97a
  focusable: false
  phantom: false
]], W, H), mapa)
win:setVisible(false)
local function peca(x, y, w, h, extra)
  return setupUI(string.format([[
UIWidget
  anchors.top: parent.top
  anchors.left: parent.left
  margin-left: %d
  margin-top: %d
  width: %d
  height: %d
  font: verdana-11px-antialised
  text-align: center
  focusable: false
%s]], x, y, w, h, extra or ""), win)
end
local tit = peca(8, 8, W - 16, 18, "  phantom: true\n  color: #ffd97a\n")
local txt = peca(8, 28, W - 16, 32, "  phantom: true\n  color: #ffffff\n  text-wrap: true\n")
local sim = peca(40, 66, 180, 28, "  phantom: false\n  background-color: #1f6b2c\n  border-width: 1\n  border-color: #8fe39a\n  color: #ffffff\n")
local nao = peca(240, 66, 120, 28, "  phantom: false\n  background-color: #5a1f19\n  border-width: 1\n  border-color: #e05a4a\n  color: #ffffff\n")
sim:setText("ACEITAR") nao:setText("AGORA NAO")
local fazer, negar, mostrando
local function clicou(f) return function(_, _, b) if b == 1 and f() then mostrando = nil win:setVisible(false) end return true end end
sim.onMouseRelease = clicou(function() if fazer then fazer() return true end end)
nao.onMouseRelease = clicou(function() if negar then negar() return true end end)
local function mostra(t, m, s, n)
  local k = t .. "|" .. m
  fazer, negar = s, n
  if mostrando == k then return end
  mostrando = k
  tit:setText(t) txt:setText(m)
  sim:setVisible(s ~= nil) nao:setVisible(n ~= nil)
  win:setHeight(s and H or 66)
  win:setVisible(true)
end
function Pala.pedirTexto() return mostrando end
macro(500, function()
  local q = Pala.questPedido and Pala.questPedido()
  if q then
    return mostra("MODO QUEST", q .. " esta chamando todas as naves. Os chars deste PC vao para a fila dele. So precisa aceitar uma vez.", Pala.questClique, Pala.questRecusar)
  end
  local c = Pala.cofrePedido and Pala.cofrePedido()
  if c and cfg.cofre then
    return mostra("BOSS COINS", "Os boss coins de todos os chars deste PC vao sempre para " .. c .. ".", Pala.cofreAceitar, Pala.cofreRecusar)
  end
  local aceitar, mudo, vem, saiu = nil, nil, 0, nil
  if Pala.questFalta and Pala.noTemplo() then aceitar, mudo, vem, saiu = Pala.questFalta() end
  if aceitar and #aceitar + #mudo + #saiu > 0 then
    local m = #aceitar > 0 and "Falta clicar em ACEITAR no PC de: " .. table.concat(aceitar, ", ") or ""
    if #mudo > 0 then m = m .. (m ~= "" and ". " or "") .. "Sem resposta: " .. table.concat(mudo, ", ") end
    if #saiu > 0 then m = m .. (m ~= "" and ". " or "") .. "Saiu: " .. table.concat(saiu, ", ") .. " (para chamar de novo, desligue e ligue o MODO QUEST)" end
    return mostra("MODO QUEST: " .. vem .. " chars de outros PCs vindo", m)
  end
  if mostrando then mostrando = nil win:setVisible(false) end
end)
