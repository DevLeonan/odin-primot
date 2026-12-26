-- CARTOES NA TELA: sessao (numeros, grafico, task) e radar de players
local mapa = modules.game_interface.gameMapPanel

local function cartao(id, altura, titulo, imagem, corTitulo, W)
  W = W or 228
  local folga = W ~= 228 and 10 or 0 -- a beirada da tela corta alguns pixels
  local root = setupUI(string.format([[
UIWidget
  id: %s
  anchors.top: parent.top
  anchors.left: parent.left
  width: %d
  height: %d
  draggable: true
  focusable: false
  phantom: false
  clipping: true
]], "tyr_" .. id, W, altura), mapa)
  Pala.vivo(function() root:setImageSource(imagem()) end)
  local c = { root = root, conteudo = {} }

  function c.filho(x, y, w, h, extra, fixo)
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
    if not fixo then table.insert(c.conteudo, widget) end
    return widget
  end
  local nome = c.filho(32, 6, 90, 14, "  phantom: true\n  text-align: left\n", true)
  nome:setText(titulo)
  Pala.vivo(function() nome:setColor(corTitulo()) end)
  c.sub = c.filho(W - 124, 6, 92, 14, "  phantom: true\n  text-align: right\n  color: #d8d8e0\n", true)
  local min = c.filho(W - 23, 5, 16, 16, "  background-color: #17171b\n  border-width: 1\n  border-color: #3a3a42\n  color: #d8d8e0\n  text-align: center\n", true)

  local function tamanho()
    local m = cfg[id .. "Min"]
    for _, w in ipairs(c.conteudo) do w:setVisible(not m) end
    local h = m and 26 or c.altura or altura
    root:setHeight(h)
    root:setImageClip({ x = 0, y = 0, width = W, height = h }) -- corta em vez de achatar
    min:setText(m and "+" or "-")
  end
  c.tamanho = tamanho
  min.onClick = function()
    cfg[id .. "Min"] = not cfg[id .. "Min"]
    tamanho()
  end

  local kx, ky = id .. "X", id .. "Y"
  local function posicionar()
    -- a posicao salva nao muda aqui: a janela pode estar pequena so por um momento
    root:setMarginLeft(math.max(0, math.min(cfg[kx], mapa:getWidth() - W - folga)))
    root:setMarginTop(math.max(0, math.min(cfg[ky], mapa:getHeight() - (id == "rivais" and root:getHeight() or 26))))
  end
  local ref
  root.onDragEnter = function(_, m) ref = { x = m.x - root:getMarginLeft(), y = m.y - root:getMarginTop() } return true end
  root.onDragMove = function(_, m)
    if not ref then return false end
    cfg[kx], cfg[ky] = m.x - ref.x, m.y - ref.y
    posicionar()
    return true
  end
  root.onDragLeave = function()
    ref = nil
    cfg[kx], cfg[ky] = root:getMarginLeft(), root:getMarginTop()
    return true
  end
  macro(1000, function() if not ref then posicionar() end end).palaTrava = true -- acompanha a janela
  root.onMouseRelease = function() return true end
  posicionar()
  table.insert(Pala.cartoes, root)
  Pala.reflexo(root, W, 26)
  return c
end

local TEXTO = "  phantom: true\n  text-align: left\n"
local function campo(w, nome, valor) w:setColoredText({ nome .. " ", "#8f8f99", tostring(valor), "#ffffff" }) end

-- ---------------------------------------------------------------- sessao
local s = cartao("sessao", 206, "SESSAO", function() return Pala.i("sessao") end, function() return Pala.cor("#ffd97a") end)
local f = {}
for i, k in ipairs({ "exp", "levels", "gold", "kills", "prox", "mortes" }) do
  f[k] = s.filho(10 + (i - 1) % 2 * 110, 32 + math.floor((i - 1) / 2) * 16, 106, 14, TEXTO)
end
f.cave = s.filho(10, 80, 208, 14, TEXTO)

-- grafico: 40 barras, cada uma com a exp de 30 segundos
local BARRAS, ALTURA = 40, 44
s.filho(10, 100, 208, ALTURA + 4, "  phantom: true\n  background-color: #141418\n  border-width: 1\n  border-color: #2c2c34\n")
local barras = {}
for i = 1, BARRAS do
  barras[i] = { w = s.filho(14 + (i - 1) * 5, 102 + ALTURA - 1, 4, 1, "  phantom: true\n  background-color: #d9a83a\n"), h = 1 }
end
Pala.animar(function(t)
  if not cfg.sessaoHud or cfg.sessaoMin then return end
  local maior = 1
  for _, v in ipairs(Pala.grafico) do maior = math.max(maior, v) end
  local vazio = BARRAS - #Pala.grafico
  for i, b in ipairs(barras) do
    local alvo = math.max(1, ALTURA * (Pala.grafico[i - vazio] or 0) / maior)
    if math.abs(alvo - b.h) >= 0.5 then
      b.h = b.h + (alvo - b.h) * 0.15
      local h = math.max(1, math.floor(b.h + 0.5))
      b.w:setHeight(h)
      b.w:setMarginTop(102 + ALTURA - h)
    end
  end
  -- a barra mais nova pulsa
  barras[BARRAS].w:setOpacity(0.65 + 0.35 * math.sin(t / 220))
end)

-- task
local taskNome = s.filho(10, 154, 208, 14, TEXTO)
s.filho(10, 172, 208, 9, "  phantom: true\n  background-color: #26262c\n  border-width: 1\n  border-color: #3a3a42\n")
local taskBarra = s.filho(11, 173, 1, 7, "  phantom: true\n  background-color: #4fae5b\n")
local taskPct = s.filho(10, 185, 208, 14, "  phantom: true\n  text-align: center\n  color: #8f8f99\n")
local larguraTask, taskK = 1, nil -- taskK: lida uma vez por segundo, e nao a cada quadro
Pala.animar(function()
  local k = taskK
  if not k or cfg.sessaoMin or not cfg.sessaoHud then return end
  local alvo = math.max(1, 206 * math.min(1, k.total and k.feito / k.total or k.feito or 0))
  if math.abs(alvo - larguraTask) < 0.3 then return end
  larguraTask = larguraTask + (alvo - larguraTask) * 0.12
  taskBarra:setWidth(math.max(1, math.floor(larguraTask)))
end)
s.tamanho()

macro(1000, function()
  s.root:setVisible(cfg.sessaoHud and not cfg.limpo and Pala.cena ~= "PVP")
  local d = Pala.sessao
  if not cfg.sessaoHud or not d then return end
  s.sub:setText(d.tempo)
  campo(f.exp, "Exp", d.exp)
  campo(f.levels, "Levels", d.levels)
  campo(f.gold, "Gold", d.gold)
  campo(f.kills, "Kills/h", d.kills)
  campo(f.prox, "Prox. level", d.prox)
  campo(f.mortes, "Mortes", d.mortes)
  local L = Pala.naveMC() and Pala.naveLider()
  campo(f.cave, "Cave", L and (L.cave or "com o lider") or d.cave) -- MC da nave: a hunt do lider, nao a selecionada aqui
  local k = Pala.taskCartao() or Pala.task
  taskK = k
  campo(taskNome, "Task", k and k.nome or "--")
  local horas = k and k.horas
  taskPct:setText(k and not k.total and "" or k and k.feito .. " / " .. k.total .. "  (" .. math.floor(k.feito * 100 / k.total) .. "%)" .. (horas and "  " .. Pala.taskTempo(horas) or "") or "Aguardando a task")
end).palaTrava = true

-- ---------------------------------------------------------------- radar de players
-- linha grande: clicou em qualquer parte dela, ataca. A ordem nao muda com a distancia e congela com o mouse em cima, para o nome nao
-- fugir na hora do clique
local LINHAS, ALT, LARG = 6, 46, 252
local r = cartao("radar", 34 + LINHAS * ALT, "RADAR PVP", function() return Pala.img .. "radar" end, function() return "#ffd0c8" end, LARG)
local CAVEIRAS = { "#e8d23c", "#54c457", "#f2f2f2", "#ff3b30", "#6a6a78" } -- amarela, verde, branca, vermelha, preta
local linhas, clicouEm = {}, -1e9
local function atacarLinha(l)
  if Pala.pausado() or not l.quem then return end
  local c = getPlayerByName(l.quem)
  if not c then return end
  clicouEm = now
  if Pala.protegido(l.quem) then return Pala.aviso(l.quem .. " e seu aliado.", "ok") end
  if Pala.ignorado(l.quem) then Pala.voltarABater(l.quem) end
  local atual = g_game.getAttackingCreature()
  if atual and atual:getId() == c:getId() then return end -- clicar de novo no mesmo alvo soltaria o ataque
  attack(c)
end
for i = 1, LINHAS do
  local y = 30 + (i - 1) * ALT
  local l = {}
  l.fundo = r.filho(6, y, 180, 42, "  background-color: #1a1417\n  border-width: 1\n  border-color: #3a2a2c\n")
  l.cor = r.filho(7, y + 1, 4, 40, "  phantom: true\n  background-color: #3a2a2c\n")
  l.nome = r.filho(16, y + 4, 128, 18, TEXTO)
  l.info = r.filho(132, y + 5, 48, 14, "  phantom: true\n  text-align: right\n  color: #d8d8e0\n")
  l.trilho = r.filho(16, y + 25, 164, 12, "  phantom: true\n  background-color: #0c0c10\n")
  l.vida = r.filho(16, y + 25, 164, 12, "  phantom: true\n  background-color: #4fae5b\n")
  l.pct = r.filho(16, y + 24, 164, 14, "  phantom: true\n  text-align: center\n  color: #ffffff\n")
  l.marca = r.filho(188, y, 60, 20, "  background-color: #3a1a1a\n  border-width: 1\n  border-color: #a03a2c\n  text-align: center\n  color: #ffc4bb\n")
  l.ignora = r.filho(188, y + 22, 60, 20, "  background-color: #26262e\n  border-width: 1\n  border-color: #4a4a56\n  text-align: center\n  color: #d8d8e0\n")
  l.pecas = { l.fundo, l.cor, l.nome, l.info, l.trilho, l.vida, l.pct, l.marca, l.ignora }
  l.fundo:setTooltip("Clique para atacar")
  l.marca:setTooltip("Marcar ou desmarcar como inimigo")
  l.ignora:setTooltip("Ignorar: ninguem da nave bate nele. Clique de novo para voltar a bater")
  l.fundo.onMousePress = function(_, _, botao) if botao == 1 then atacarLinha(l) return true end end -- no aperto, sem esperar soltar
  l.marca.onClick = function() if l.quem and not Pala.protegido(l.quem) then clicouEm = now Pala.marcarInimigo(l.quem) end end
  l.ignora.onClick = function()
    if not l.quem then return end
    clicouEm = now
    if Pala.ignorado(l.quem) then Pala.voltarABater(l.quem) else Pala.ignorarAlvo(l.quem) end
  end
  linhas[i] = l
end
local function mouseEmCima()
  local ok, v = pcall(function() return r.root:containsPoint(g_window.getMousePosition()) end)
  return ok and v == true
end

local visiveis = -1
local ordem, chegou, conta = {}, {}, 0 -- ordem: nomes como estao na tela
macro(150, function()
  local lista, porNome = {}, {}
  if cfg.radar and not isInPz() then
    for _, c in ipairs(getSpectators(false)) do
      if c:isPlayer() and not c:isLocalPlayer() and not Pala.daNave(c:getName()) then -- os da nave ja tem lista propria
        local tipo = Pala.aliado(c) and 3 or Pala.ehInimigo(c) and 1 or 2
        local p = { c = c, nome = c:getName(), tipo = tipo, d = getDistanceBetween(pos(), c:getPosition()) }
        table.insert(lista, p)
        porNome[p.nome] = p
        if not chegou[p.nome] then conta = conta + 1 chegou[p.nome] = { n = conta } end
        chegou[p.nome].t = now
      end
    end
    for n, x in pairs(chegou) do if now - x.t > 5000 then chegou[n] = nil end end -- saiu e voltou logo: mesmo lugar
    -- inimigos primeiro, depois quem apareceu antes. Mais gente que linhas: os mais perto ficam
    if #lista > LINHAS then
      table.sort(lista, function(a, b) if a.tipo ~= b.tipo then return a.tipo < b.tipo end return a.d < b.d end)
      while #lista > LINHAS do table.remove(lista) end
    end
    table.sort(lista, function(a, b) if a.tipo ~= b.tipo then return a.tipo < b.tipo end return chegou[a.nome].n < chegou[b.nome].n end)
  end
  local preso = #ordem > 0 and #lista > 0 and (mouseEmCima() or now - clicouEm < 1200)
  if preso then -- ninguem troca de linha; quem chegou entra embaixo
    local tem = {}
    for _, n in ipairs(ordem) do tem[n] = true end
    for _, p in ipairs(lista) do if not tem[p.nome] and #ordem < LINHAS then table.insert(ordem, p.nome) end end
  else
    ordem = {}
    for i, p in ipairs(lista) do ordem[i] = p.nome end
  end
  -- no modo PVP o radar fica sempre na tela
  local fixo = cfg.radar and Pala.cena == "PVP" and not cfg.limpo
  r.root:setVisible(#lista > 0 and (not cfg.limpo or Pala.emPvp) or fixo)
  if #lista == 0 then
    if fixo and visiveis ~= 0 then
      visiveis, r.altura = 0, 34
      r.tamanho()
      for _, l in ipairs(linhas) do l.quem = nil for _, w in ipairs(l.pecas) do w:setVisible(false) end end
    end
    if fixo then r.sub:setText("area livre") r.sub:setColor("#8fe39a") end
    return
  end

  local n, inimigos = #ordem, 0
  for _, p in pairs(porNome) do if p.tipo == 1 then inimigos = inimigos + 1 end end
  if n ~= visiveis then
    visiveis = n
    r.altura = 34 + n * ALT
    r.tamanho()
  end
  r.sub:setText(inimigos > 0 and inimigos .. " inimigo" .. (inimigos > 1 and "s" or "") or #lista .. " na tela")
  r.sub:setColor(inimigos > 0 and "#ff7a6a" or "#d8d8e0")
  if cfg.radarMin then return end
  local alvo = Pala.alvo()
  for i, l in ipairs(linhas) do
    local nome = i <= n and ordem[i] or nil
    local p = nome and porNome[nome]
    if (nome ~= nil) ~= l.ligada then l.ligada = nome ~= nil for _, w in ipairs(l.pecas) do w:setVisible(l.ligada) end end
    if nome and l.quem ~= nome then
      l.nome:setFont(#nome <= 15 and "sans-bold-16px" or "verdana-11px-antialised") -- nome comprido nao cabe na letra grande
      l.nome:setText(nome)
    end
    l.quem = nome
    if nome and not p then -- saiu da tela com o mouse em cima do radar: guarda o lugar
      l.tipo, l.alvo = 2, false
      l.nome:setColor("#6d6d78")
      l.info:setText("saiu")
      l.pct:setText("")
      l.vida:setWidth(1)
    elseif p then
      local hpp = p.c:getHealthPercent()
      local ign = Pala.ignorado(nome) and true or false
      local meu = Pala.protegido(nome)
      l.tipo, l.alvo = ign and 2 or p.tipo, alvo ~= nil and alvo:getId() == p.c:getId()
      l.cor:setBackgroundColor(CAVEIRAS[p.c:getSkull()] or "#3a2a2c")
      l.nome:setColor(ign and "#8f8f99" or l.alvo and "#ffd97a" or p.tipo == 1 and "#ff8f80" or p.tipo == 3 and "#8fe39a" or "#ffffff")
      l.info:setText(p.d .. " sqm")
      l.pct:setText(l.alvo and "ALVO  " .. hpp .. "%" or hpp .. "%")
      l.vida:setWidth(math.max(1, math.floor(164 * hpp / 100)))
      l.vida:setBackgroundColor(hpp > 60 and "#2f7d3b" or hpp > 25 and "#a87a1c" or "#b83a2c")
      l.marca:setText(meu and "ALIADO" or Pala.ehInimigo(p.c) and "INIMIGO" or "MARCAR")
      l.marca:setColor(meu and "#8fe39a" or "#ffc4bb")
      l.marca:setBackgroundColor(Pala.ehInimigo(p.c) and "#7a1f19" or "#26262e")
      l.ignora:setText(ign and "VOLTAR" or "IGNORAR")
      l.ignora:setColor(ign and "#8fe39a" or "#d8d8e0")
    end
    if nome then l.fundo:setBorderWidth(l.alvo and 2 or 1) l.fundo:setBorderColor(l.alvo and "#ffd97a" or l.tipo == 1 and "#a03a2c" or "#3a2a2c") end
  end
end).palaTrava = true
Pala.animar(function(t) -- linha de inimigo pulsa
  for _, l in ipairs(linhas) do
    if l.quem then l.fundo:setBackgroundColor(l.alvo and "#33270f" or l.tipo == 1 and (math.floor(t / 350) % 2 == 0 and "#3a1a1a" or "#2a1517") or "#1a1417") end
  end
end)
r.tamanho()
r.root:setVisible(false)

-- ---------------------------------------------------------------- rivais: top 3, uma lista por aba, linha grande com botao CACAR
if type(cfg.rivaisX) ~= "number" then cfg.rivaisX, cfg.rivaisY = cfg.sessaoX, cfg.sessaoY + 208 end
if cfg.rivaisMin == nil then cfg.rivaisMin = false end
local ABAS_R = { { "algozes", "MATAM", "Quem mais nos mata" }, { "ultimos", "ULTIMOS", "Quem nos matou por ultimo" }, { "vitimas", "MATAMOS", "Quem nos mais matamos" } }
local function acharAba(k) for i, a in ipairs(ABAS_R) do if a[1] == k then return i end end return 1 end
local ALT_R = 34
local v = cartao("rivais", 56 + 3 * ALT_R, "RIVAIS", function() return Pala.i("sessao") end, function() return Pala.cor("#ffd97a") end)
v.sub:setText("top 3")
local abasR, linhasR, refazer = {}, {}, nil
for i, a in ipairs(ABAS_R) do
  local w = v.filho(8 + (i - 1) * 71, 30, 70, 20, "  border-width: 1\n  text-align: center\n")
  w:setText(a[2])
  w:setTooltip(a[3])
  w.onClick = function() cfg.rivaisAba = a[1] refazer() end
  abasR[i] = w
end
local function pintarAbas()
  local atual = acharAba(cfg.rivaisAba)
  for i, w in ipairs(abasR) do
    w:setBackgroundColor(i == atual and "#3a1a1a" or "#17171b")
    w:setBorderColor(i == atual and "#a03a2c" or "#3a3a42")
    w:setColor(i == atual and "#ffc4bb" or "#8f8f99")
  end
end
for i = 1, 3 do
  local y = 53 + (i - 1) * ALT_R
  local l = {}
  l.fundo = v.filho(8, y, 212, 32, "  phantom: true\n  background-color: #18181d\n  border-width: 1\n  border-color: #2c2c34\n")
  l.pos = v.filho(11, y + 6, 20, 20, "  phantom: true\n  text-align: center\n  color: #ffd97a\n")
  l.pos:setFont("sans-bold-16px")
  l.nome = v.filho(33, y + 3, 124, 14, TEXTO .. "  color: #ffffff\n")
  l.info = v.filho(33, y + 16, 124, 14, TEXTO .. "  color: #a9a9b5\n")
  l.botao = v.filho(158, y + 4, 58, 24, "  background-color: #26262e\n  border-width: 1\n  border-color: #4a4a56\n  text-align: center\n  color: #ffc4bb\n")
  l.botao.onClick = function()
    if not l.quem then return end
    local n = Pala.cacaInfo()
    if n and n:lower() == l.quem:lower() then l.clicou = nil Pala.pararCaca()
    elseif Pala.protegido(l.quem) then Pala.aviso(l.quem .. " e seu aliado.", "ok")
    elseif now - (l.clicou or -1e9) < 3000 then l.clicou = nil Pala.cacarPlayer(l.quem) -- 2o clique confirma: um clique sem querer nao manda a nave
    else l.clicou = now end
    refazer()
  end
  linhasR[i] = l
end
refazer = function()
  pintarAbas()
  if not Pala.rivais then return end
  local aba = ABAS_R[acharAba(cfg.rivaisAba)][1]
  local lista, cacando = Pala.rivais()[aba], Pala.cacaInfo()
  for i, l in ipairs(linhasR) do
    local e = lista[i]
    if l.quem ~= (e and e.nome) then l.quem, l.clicou = e and e.nome, nil end
    local nele = e and cacando and cacando:lower() == e.nome:lower()
    local pede = e and now - (l.clicou or -1e9) < 3000
    l.pos:setText(e and tostring(i) or "")
    l.nome:setText(e and e.nome or "--")
    l.nome:setColor(e and "#ffffff" or "#5d5d68")
    l.info:setText(not e and "" or aba == "ultimos" and "nos matou ha " .. Pala.rivalTempo(e.ts) or aba == "algozes" and "nos matou " .. e.n .. "x" or "matamos " .. e.n .. "x")
    l.botao:setText(not e and "" or nele and "PARAR" or pede and "SIM?" or "CACAR")
    l.botao:setBackgroundColor(nele and "#7a1f19" or pede and "#5a4310" or "#26262e")
    l.botao:setBorderColor(nele and "#e05a4a" or pede and "#ffd97a" or "#4a4a56")
    l.botao:setColor(nele and "#ffffff" or pede and "#ffd97a" or "#ffc4bb")
    if not cfg.rivaisMin then l.botao:setVisible(e ~= nil) end
  end
end
v.tamanho()
macro(300, function()
  v.root:setVisible(cfg.rivaisHud and not cfg.limpo and Pala.cena ~= "PVP")
  if cfg.rivaisHud and not cfg.rivaisMin then refazer() end
end).palaTrava = true

-- ---------------------------------------------------------------- faixa da caca: aparece em todos os chars da nave, com um PARAR grande
local faixa = setupUI([[
UIWidget
  anchors.top: parent.top
  anchors.horizontalCenter: parent.horizontalCenter
  margin-top: 46
  width: 380
  height: 40
  background-color: #1a0d0ee0
  border-width: 1
  border-color: #a03a2c
  focusable: false

  UIWidget
    id: nome
    anchors.top: parent.top
    anchors.left: parent.left
    margin-left: 12
    margin-top: 3
    width: 262
    height: 18
    font: sans-bold-16px
    text-align: left
    color: #ffc4bb
    phantom: true

  UIWidget
    id: info
    anchors.top: parent.top
    anchors.left: parent.left
    margin-left: 12
    margin-top: 22
    width: 262
    height: 14
    font: verdana-11px-antialised
    text-align: left
    color: #d8d8e0
    phantom: true

  UIWidget
    id: parar
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    margin-right: 6
    width: 92
    height: 28
    background-color: #7a1f19
    border-width: 1
    border-color: #e05a4a
    font: verdana-11px-antialised
    text-align: center
    color: #ffffff

    $hover:
      background-color: #a02a22
]], mapa)
faixa.parar:setText("PARAR CACA")
faixa.parar.onClick = function() Pala.pararCaca() faixa:setVisible(false) end
faixa:setVisible(false)
macro(200, function()
  local n, sit = Pala.cacaInfo()
  local ver = n ~= nil and not Pala.revidando() and not Pala.duelando
  if faixa:isVisible() ~= ver then faixa:setVisible(ver) end
  if not ver then return end
  local a, b = "CACANDO " .. (#n > 16 and n:sub(1, 15) .. "." or n):upper(), tostring(sit)
  if faixa.nome:getText() ~= a then faixa.nome:setText(a) end
  if faixa.info:getText() ~= b then faixa.info:setText(b) end
end).palaTrava = true
