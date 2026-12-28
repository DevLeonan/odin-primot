-- BOSSES E MISSAO: uma janela so, com a missao diaria e a espera de cada boss, um char do lado do outro.
-- VERDE = pronto, cinza = quanto falta, dourado = falta menos de 1 h, vermelho = me venceu da ultima vez (tenta de novo quando liberar).
-- Abre no botao BOSSES da tela, no MENU ou na aba Cave. Os dados vem de boss.lua e diaria.lua; aqui so se mostra.
local raizUI = g_ui.getRootWidget()
for _, w in ipairs(raizUI:getChildren()) do if w:getId() == "odinBosses" then w:destroy() end end -- sobra de quando o bot recarregou
local LADO, CEL, LIN, MAXC, MAXL = 158, 92, 21, 4, 20
local win = setupUI([[
UIWidget
  id: odinBosses
  anchors.horizontalCenter: parent.horizontalCenter
  anchors.verticalCenter: parent.verticalCenter
  width: 470
  height: 400
  background-color: #0d0d12f5
  border-width: 1
  border-color: #8a6a2a
  focusable: true
  phantom: false
]], raizUI)
win:setVisible(false)
win.onMouseRelease = function() return true end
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
%s]], x, y, w, h, extra or ""), win)
end
local FIXO = "  phantom: true\n"
local function por(w, t, cor) if w:getText() ~= t then w:setText(t) end if cor then w:setColor(cor) end end
local function tempo(s) s = math.max(0, math.floor(s)) if s < 60 then return "ja" end return s >= 3600 and string.format("%dh%02d", math.floor(s / 3600), math.floor(s % 3600 / 60)) or math.floor(s / 60) .. " min" end
local function milhar(n) local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1."):reverse() return (s:gsub("^%.", "")) end

local tit = peca(14, 9, 300, 20, FIXO .. "  text-align: left\n  color: #ffd97a\n")
tit:setFont("sans-bold-16px") tit:setText("BOSSES E MISSAO")
local X = peca(0, 8, 24, 22, "  background-color: #7a1f19\n  border-width: 1\n  border-color: #e05a4a\n  color: #ffffff\n  text-align: center\n")
X:setText("X")
X.onClick = function() win:setVisible(false) end
local cab, miss, barras, trilhos = {}, {}, {}, {}
for i = 1, MAXC do cab[i] = peca(0, 36, CEL - 4, 30, FIXO .. "  text-align: center\n  color: #e8e8ee\n") end
local mNome = peca(14, 70, LADO, 15, FIXO .. "  text-align: left\n  color: #ffd97a\n")
local mBichos = peca(14, 85, LADO, 28, "  text-align: topLeft\n  color: #8f8f99\n")
for i = 1, MAXC do
  miss[i] = peca(0, 72, CEL - 4, 16, FIXO .. "  text-align: center\n")
  trilhos[i] = peca(0, 91, CEL - 16, 6, FIXO .. "  background-color: #2a2a31\n")
  barras[i] = peca(0, 91, 1, 6, FIXO .. "  background-color: #4fae5b\n")
end
local risco = peca(14, 116, 10, 1, FIXO .. "  background-color: #3a3222\n")
local linhas = {}
for r = 1, MAXL do
  local y = 122 + (r - 1) * LIN
  local l = { fundo = peca(8, y, 10, LIN, FIXO .. (r % 2 == 1 and "  background-color: #15151b\n" or "")), nome = peca(14, y, LADO, LIN, "  text-align: left\n  color: #e8e8ee\n"), c = {} }
  for i = 1, MAXC do l.c[i] = peca(0, y + 2, CEL - 8, LIN - 4, "  text-align: center\n") end
  linhas[r] = l
end
local resto = peca(14, 0, 10, 15, FIXO .. "  text-align: left\n  color: #6d6d76\n")
local hoje = peca(14, 0, 10, 16, FIXO .. "  text-align: left\n  color: #ffd97a\n")
local bJa = peca(0, 0, 130, 24, "  background-color: #241c0c\n  border-width: 1\n  border-color: #a07c30\n  color: #ffd97a\n  text-align: center\n")
bJa.onClick = function() if Pala.bossAgora then Pala.bossAgora() end end

local ORDEM = { EK = 1, RP = 2, ED = 3, MS = 4 }
local function chars()
  local l = {}
  if Pala.bossTabela then l[1] = Pala.bossTabela() end
  for _, d in ipairs(Pala.bossDosOutros and Pala.bossDosOutros() or {}) do if #l < MAXC then l[#l + 1] = d end end
  table.sort(l, function(a, b) local x, y = ORDEM[a.voc] or 9, ORDEM[b.voc] or 9 if x ~= y then return x < y end return tostring(a.nome) < tostring(b.nome) end)
  return l
end
local VAZIO = "#00000000"
local function celula(w, t, cor, fundo, dica)
  por(w, t, cor)
  w:setBackgroundColor(fundo or VAZIO)
  if w.odinDica ~= dica then w.odinDica = dica w:setTooltip(dica or "") end
end
local function pintar()
  local L, agora = chars(), os.time()
  local n = math.max(1, #L)
  local larg = 14 + LADO + n * CEL + 10
  if larg < 340 then larg = 340 end
  win:setWidth(larg)
  X:setMarginLeft(larg - 32)
  risco:setWidth(larg - 28)
  local function x(i) return 14 + LADO + (i - 1) * CEL end
  -- quem
  for i = 1, MAXC do
    local c = L[i]
    for _, w in ipairs({ cab[i], miss[i], trilhos[i], barras[i] }) do w:setVisible(c ~= nil) end
    if c then
      local nome = tostring(c.nome)
      por(cab[i], (#nome > 12 and nome:sub(1, 11) .. "." or nome) .. "\n" .. tostring(c.voc) .. "  " .. tostring(c.lvl), c.cham and "#ffb84d" or "#e8e8ee")
      cab[i]:setMarginLeft(x(i)) miss[i]:setMarginLeft(x(i)) trilhos[i]:setMarginLeft(x(i) + 6) barras[i]:setMarginLeft(x(i) + 6)
    end
  end
  -- missao diaria
  local bichos, coins
  for i, c in ipairs(L) do
    local d = c.d
    local tem = type(d) == "table" and (tonumber(d.t) or 0) > 0
    trilhos[i]:setVisible(tem) barras[i]:setVisible(tem)
    if tem then
      local p = d.ok and 1 or math.min(1, (tonumber(d.f) or 0) / d.t)
      por(miss[i], d.ok and "FEITA" or milhar(d.f or 0) .. "/" .. milhar(d.t), d.ok and "#8fe39a" or "#ffffff")
      barras[i]:setWidth(math.max(1, math.floor((CEL - 16) * p)))
      if not d.ok or not bichos then bichos, coins = type(d.b) == "table" and d.b or {}, d.c end
    else por(miss[i], "sem noticia", "#6d6d76") end
  end
  por(mNome, "MISSAO DIARIA" .. (coins and "  +" .. coins .. " coins" or ""))
  local tb = bichos and table.concat(bichos, ", ") or "o servidor mostra quando\no char entra no jogo"
  por(mBichos, bichos and #tb > 25 and tb:sub(1, 24) .. "." or tb)
  mBichos:setTooltip(bichos and tb or "")
  -- bosses: so os que algum char ja pode fazer; os outros viram uma linha no fim
  local r, espera, prontos, menor = 0, {}, 0, nil
  local base = L[1] and L[1].l or {}
  for k, b in ipairs(base) do
    local algum, pede, task = false, nil, false
    for _, c in ipairs(L) do local s = c.l[k] if s and not s.lv and not s.tr then algum = true elseif s and s.lv then pede = math.min(pede or 1e9, s.lv) elseif s then task = true end end
    if algum and r < MAXL then
      r = r + 1
      local lin = linhas[r]
      por(lin.nome, b.n)
      for i = 1, MAXC do
        local w, c = lin.c[i], L[i]
        local s = c and c.l[k]
        w:setVisible(s ~= nil)
        if s then
          w:setMarginLeft(x(i) + 2)
          local f = (tonumber(s.t) or 0) - agora
          if s.ag then celula(w, "LUTANDO", "#1a1206", "#ffb84d")
          elseif s.lv then celula(w, "lvl " .. s.lv, "#5a5a66", nil, "A porta pede level " .. s.lv)
          elseif s.tr then celula(w, "faltam tasks", "#5a5a66")
          elseif s.no then celula(w, "forte", "#b0463c", nil, tostring(s.p or "") .. ". Tenta de novo 10 levels acima ou em 2 dias")
          elseif f <= 0 then prontos = prontos + 1 celula(w, s.p and "REVANCHE" or "PRONTO", s.p and "#ffc4bb" or "#c8f7cd", s.p and "#5a1c1c" or "#1d3a24", s.p)
          else
            menor = math.min(menor or f, f)
            celula(w, tempo(f), s.p and "#ff7a6a" or f < 3600 and "#ffd97a" or "#a9a9b5", nil, s.p and "Da ultima vez: " .. s.p or nil)
          end
        end
      end
    elseif pede then
      espera[pede] = espera[pede] or {}
      table.insert(espera[pede], b.n)
    end
  end
  for i = 1, MAXL do
    local on = i <= r
    linhas[i].fundo:setVisible(on) linhas[i].nome:setVisible(on)
    if on then linhas[i].fundo:setWidth(larg - 16) else for _, w in ipairs(linhas[i].c) do w:setVisible(false) end end
  end
  local prox
  for lv in pairs(espera) do if not prox or lv < prox then prox = lv end end
  local y = 126 + r * LIN
  resto:setVisible(prox ~= nil)
  if prox then
    resto:setMarginTop(y) resto:setWidth(larg - 28)
    por(resto, "Level " .. prox .. " libera: " .. table.concat(espera[prox], ", "))
    y = y + 18
  end
  local nb, nm = 0, 0
  for _, c in ipairs(L) do nb, nm = nb + (tonumber(c.hj) or 0), nm + (tonumber(c.mo) or 0) end
  hoje:setMarginTop(y + 8) hoje:setWidth(larg - 160)
  por(hoje, "Hoje: " .. nb .. " bosses, " .. nm .. " boss coins")
  bJa:setMarginTop(y + 4) bJa:setMarginLeft(larg - 144)
  por(bJa, Pala.bossando and Pala.bossando() and "PARAR OS BOSSES" or "FAZER AGORA")
  win:setHeight(y + 38)
  return prontos, menor
end
function Pala.abrirBosses()
  if win:isVisible() then return win:setVisible(false) end
  pcall(pintar)
  win:setVisible(true) win:raise() win:focus()
end
onKeyDown(function(k) if k == "Escape" and win:isVisible() then win:setVisible(false) end end)

-- ---------------------------------------------------------------- o botao na tela, do lado do MENU
local mapa = modules.game_interface.gameMapPanel
local b = setupUI([[
UIWidget
  anchors.top: parent.top
  anchors.left: parent.left
  width: 86
  height: 40
  background-color: #1a140aee
  border-width: 1
  border-color: #8a6a2a
  focusable: false
  phantom: false

  UIWidget
    id: um
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    margin-top: 5
    height: 14
    font: verdana-11px-antialised
    text-align: center
    color: #ffd97a
    phantom: true

  UIWidget
    id: dois
    anchors.top: um.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    margin-top: 2
    height: 14
    font: verdana-11px-antialised
    text-align: center
    phantom: true
]], mapa)
b.um:setText("BOSSES")
b:setTooltip("Espera de cada boss e a missao diaria de todos os seus chars")
b.onClick = function() Pala.abrirBosses() end
b.onMouseRelease = function() return true end
macro(1000, function()
  local p = Pala.cartoes and Pala.cartoes[1]
  b:setVisible(cfg.hud and not cfg.limpo and p ~= nil)
  if p then
    local y = p:getMarginTop() - 44
    b:setMarginLeft(p:getMarginLeft() + 232)
    b:setMarginTop(y >= 0 and y or p:getMarginTop() + p:getHeight() + 4)
  end
  local ok, prontos, menor = pcall(pintar)
  if not ok then prontos, menor = 0, nil end
  if Pala.bossando and Pala.bossando() then por(b.dois, "fazendo", "#ffb84d")
  elseif prontos > 0 then por(b.dois, prontos .. (prontos > 1 and " prontos" or " pronto"), "#8fe39a")
  else por(b.dois, menor and tempo(menor) or "?", "#a9a9b5") end
end).palaTrava = true
