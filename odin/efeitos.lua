-- EFEITOS: avisos animados, faixa de conquista, borda de perigo, abertura
local mapa = modules.game_interface.gameMapPanel
local animacoes = {}
function Pala.animar(f) if not OdinSeguro then table.insert(animacoes, f) end end

local function camada(largura, altura, extra)
  local w = setupUI(string.format([[
UIWidget
  anchors.top: parent.top
  anchors.horizontalCenter: parent.horizontalCenter
  width: %d
  height: %d
  phantom: true
  focusable: false
  text-align: center
  font: verdana-11px-antialised
%s]], largura, altura, extra or ""), mapa)
  w:setVisible(false)
  return w
end

-- ---------------------------------------------------------------- avisos que deslizam no topo
local AVISOS, fila = 3, {}
local cartoes = {}
for i = 1, AVISOS do
  local w = camada(420, 46, "  text-wrap: true\n  color: white\n")
  cartoes[i] = { w = w }
end
local CORES = { perigo = { "faixa_perigo", "#ffc4bb" }, ok = { "faixa_ok", "#c8f7cd" } }

local textoSimples = Pala.aviso
function Pala.aviso(text, tipo)
  if not cfg.fxAvisos then return textoSimples(text) end
  -- repetido na tela: so renova o tempo
  for _, c in ipairs(cartoes) do
    if c.text == text and c.t then c.t = math.max(c.t, now - 250) return end
  end
  table.insert(fila, { text = text, tipo = tipo })
  if #fila > 6 then table.remove(fila, 1) end
end

Pala.animar(function(t)
  local livre
  for _, c in ipairs(cartoes) do if not c.t then livre = livre or c end end
  if livre and #fila > 0 then
    local a = table.remove(fila, 1)
    local cor = CORES[a.tipo] or { "faixa", Pala.cor("#ffe9b8") }
    livre.t, livre.text, livre.y = t, a.text, nil
    livre.w:setImageSource(Pala.i(cor[1]))
    livre.w:setColor(cor[2])
    livre.w:setText(a.text)
    livre.w:setVisible(true)
  end
  -- os mais novos ficam em cima
  local vivos = {}
  for _, c in ipairs(cartoes) do if c.t then table.insert(vivos, c) end end
  table.sort(vivos, function(a, b) return a.t > b.t end)
  for i, c in ipairs(vivos) do
    local idade = t - c.t
    local alvo = 88 + (i - 1) * 50
    c.y = c.y and c.y + (alvo - c.y) * 0.25 or alvo - 30
    local op = math.min(1, idade / 250)
    if idade > 4200 then op = math.max(0, 1 - (idade - 4200) / 500) end
    c.w:setMarginTop(math.floor(c.y))
    c.w:setOpacity(op)
    if idade > 4700 then
      c.t, c.text = nil, nil
      c.w:setVisible(false)
    end
  end
end)

-- ---------------------------------------------------------------- conquista (level, reset, drop raro)
local grande = camada(420, 46, "  color: #ffd97a\n")
Pala.vivo(function()
  grande:setImageSource(Pala.i("faixa"))
  grande:setColor(Pala.cor("#ffd97a"))
end)
grande:setFont("sans-bold-16px")
local grandeT
function Pala.conquista(text)
  if not cfg.fxAvisos then return Pala.aviso(text) end
  grande:setText(text)
  grande:setVisible(true)
  Pala.explosao()
  grandeT = now
end
Pala.animar(function(t)
  if not grandeT then return end
  local idade = t - grandeT
  if idade > 3500 then
    grandeT = nil
    return grande:setVisible(false)
  end
  local op = idade < 300 and idade / 300 or idade > 2900 and (3500 - idade) / 600 or 1
  grande:setMarginTop(math.floor(mapa:getHeight() * 0.28 - 14 * math.min(1, idade / 500)))
  grande:setOpacity(op * (0.88 + 0.12 * math.sin(idade / 90)))
end)

local levelAntes = lvl()
macro(500, function()
  local l = lvl()
  if l > levelAntes then Pala.conquista("LEVEL " .. l .. "!") end
  levelAntes = l
end).palaTrava = true

-- ---------------------------------------------------------------- borda vermelha com vida baixa
local perigo = setupUI([[
UIWidget
  anchors.fill: parent
  phantom: true
  focusable: false
]], mapa)
perigo:setImageSource(Pala.i("perigo"))
perigo:setVisible(false)
Pala.animar(function(t)
  local hpp = hppercent()
  local on = cfg.fxPerigo and hpp > 0 and hpp <= cfg.hpCritico
  if perigo.ligado ~= on then
    perigo.ligado = on
    perigo:setVisible(on)
  end
  if on then perigo:setOpacity(0.55 + 0.4 * math.sin(t / 130)) end
end)

-- borda azul com mana baixa
local manaBorda = setupUI([[
UIWidget
  anchors.fill: parent
  phantom: true
  focusable: false
]], mapa)
manaBorda:setImageSource(Pala.img .. "mana")
manaBorda:setVisible(false)
Pala.animar(function(t)
  local on = cfg.fxMana and hppercent() > cfg.hpCritico and manapercent() <= cfg.fxManaPct
  if manaBorda.ligado ~= on then
    manaBorda.ligado = on
    manaBorda:setVisible(on)
  end
  if on then manaBorda:setOpacity(0.4 + 0.25 * math.sin(t / 260)) end
end)

-- ---------------------------------------------------------------- reflexo que passa pelos cabecalhos
function Pala.reflexo(pai, largura, altura)
  local janela = setupUI(string.format([[
UIWidget
  anchors.top: parent.top
  anchors.left: parent.left
  margin-top: 1
  margin-left: 1
  width: %d
  height: %d
  phantom: true
  clipping: true

  UIWidget
    id: luz
    anchors.top: parent.top
    anchors.left: parent.left
    margin-left: -60
    width: 60
    height: 36
    phantom: true
]], largura - 2, altura - 2), pai)
  janela.luz:setImageSource(Pala.img .. "reflexo")
  local atraso = math.random(0, 2500)
  Pala.animar(function(t)
    if not cfg.fxReflexo then return janela.luz:setMarginLeft(-60) end
    local f = (t + atraso) % 5000 / 900 -- passa em 0,9s, a cada 5s
    janela.luz:setMarginLeft(f <= 1 and math.floor(-60 + (largura + 60) * f) or -60)
  end)
end

-- ---------------------------------------------------------------- faiscas
local faiscas = {}
for i = 1, 18 do
  local w = setupUI([[
UIWidget
  anchors.top: parent.top
  anchors.left: parent.left
  width: 16
  height: 16
  phantom: true
  focusable: false
]], mapa)
  Pala.vivo(function() w:setImageSource(Pala.i("faisca")) end)
  w:setVisible(false)
  faiscas[i] = { w = w }
end
function Pala.explosao()
  if not cfg.fxFaiscas then return end
  local cx, cy = mapa:getWidth() / 2, mapa:getHeight() * 0.28 + 15
  for i, f in ipairs(faiscas) do
    local ang = i / #faiscas * 6.283 + math.random() * 0.3
    local v = 2.5 + math.random() * 4
    f.x, f.y, f.vx, f.vy, f.t = cx, cy, math.cos(ang) * v * 2.2, math.sin(ang) * v - 1.5, now + math.random(0, 120)
    f.w:setVisible(true)
  end
end
Pala.animar(function(t)
  for _, f in ipairs(faiscas) do
    if f.t then
      local idade = t - f.t
      if idade > 1300 then
        f.t = nil
        f.w:setVisible(false)
      else
        f.vx, f.vy = f.vx * 0.96, f.vy * 0.96 + 0.18 -- atrito e gravidade
        f.x, f.y = f.x + f.vx, f.y + f.vy
        f.w:setMarginLeft(math.max(0, math.floor(f.x - 8)))
        f.w:setMarginTop(math.max(0, math.floor(f.y - 8)))
        f.w:setOpacity(math.max(0, 1 - math.max(0, idade) / 1300))
      end
    end
  end
end)

-- ---------------------------------------------------------------- abertura
if cfg.fxAbertura then
  local w = camada(220, 220)
  w:setImageSource(Pala.i("abertura"))
  w:setVisible(true)
  local inicio = now
  Pala.animar(function(t)
    if not w then return true end
    local idade = t - inicio
    if idade > 2200 then
      w:destroy()
      w = nil
      return
    end
    w:setMarginTop(math.floor(mapa:getHeight() * 0.5 - 110 - 12 * math.sin(math.min(1, idade / 700) * 1.57)))
    w:setOpacity(idade < 500 and idade / 500 or idade > 1500 and (2200 - idade) / 700 or 1)
  end)
end

-- ---------------------------------------------------------------- outfit arco-iris (so aparece para voce)
local original
macro(300, function()
  if cfg.fxOutfit then
    local o = player:getOutfit()
    if not original then original = { head = o.head, body = o.body, legs = o.legs, feet = o.feet } end
    local c = math.floor(now / 300) % 18
    o.head, o.body, o.legs, o.feet = 77 + c, 77 + (c + 4) % 18, 77 + (c + 8) % 18, 77 + (c + 12) % 18
    player:setOutfit(o)
  elseif original then
    local o = player:getOutfit()
    o.head, o.body, o.legs, o.feet = original.head, original.body, original.legs, original.feet
    player:setOutfit(o)
    original = nil
  end
end).palaTrava = true

-- motor: 20 quadros por segundo. Um efeito com erro e desligado, sem derrubar os outros
macro(50, function()
  for i = #animacoes, 1, -1 do
    local ok, err = pcall(animacoes[i], now)
    if not ok then
      table.remove(animacoes, i)
      warn("Efeito desligado: " .. tostring(err))
    end
  end
end).palaTrava = true

function Pala.secaoEfeitos()
  Pala.usarAba("Util")
  Pala.titulo("Visual e efeitos")
  local tema = Pala.botao("", Pala.trocarTema)
  tema:setTooltip("Clique para trocar: dourado, rubi, safira, esmeralda, ametista. PVP e sempre rubi, e o AFK safira")
  Pala.vivo(function() tema:setText("Tema da hunt: " .. cfg.tema) end)
  Pala.switch("autoCena", "Visual PVP automatico", "Entrou em combate com player: o client inteiro vira PVP. Acabou, volta. Nao muda suas opcoes de cura e ataque")
  Pala.switch("fxMoldura", "Cantos e emblema")
  Pala.switch("fxParticulas", "Particulas")
  Pala.switch("fxCombo", "Contador de combo")
  Pala.switch("fxDuelo", "Placar do duelo")
  Pala.switch("clienteTyr", "Janelas no tema ODIN", "Battle, skills, inventario, chat, barras e botoes do client. Desligue para voltar ao visual original")
  Pala.switch("hud", "Painel na tela")
  Pala.switch("sessaoHud", "Cartao da sessao")
  Pala.switch("radar", "Radar de players")
  Pala.switch("fxAlvo", "Painel do alvo")
  Pala.switch("fxAvisos", "Avisos animados")
  Pala.switch("fxPerigo", "Borda de perigo", "A tela pulsa em vermelho com a vida critica")
  Pala.switch("fxMana", "Borda de mana")
  Pala.slider("fxManaPct", "Mana baixa: %d%", 5, 60)
  Pala.switch("fxFaiscas", "Faiscas", "Explosao de faiscas ao upar, resetar e em drop raro")
  Pala.switch("fxReflexo", "Reflexo de luz")
  Pala.switch("fxBrilho", "Brilho da runa")
  Pala.switch("fxAbertura", "Abertura ao ligar")
  Pala.switch("fxOutfit", "Outfit arco-iris", "Muda as cores so na sua tela; os outros players nao veem")
end
