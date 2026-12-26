-- CENAS: HUNT, PVP e AFK mudam a tela inteira (cores, cartoes, enfeites e animacoes).
-- A cena e so visual. O que liga cura, ataque etc. sao os botoes de modo (inicio.lua).
local mapa = modules.game_interface.gameMapPanel
local CENAS = {
  HUNT = { cena = "cena_hunt", emblema = "emblema_hunt", vy = -1.1, brilho = 0.75 },
  PVP = { cena = "cena_pvp", emblema = "emblema_pvp", vy = -2.4, brilho = 1 },
  AFK = { cena = "cena_afk", emblema = "emblema_afk", vy = 0.7, brilho = 0.6 },
}

local function peca(extra)
  local w = setupUI("UIWidget\n  phantom: true\n  focusable: false\n" .. extra, mapa)
  w:setVisible(false)
  return w
end
local function mostrar(w, on) -- so chama o client quando muda
  if w.on ~= on then
    w.on = on
    w:setVisible(on)
  end
end

-- ---------------------------------------------------------------- enfeites: cantos e emblema
local cantos = {
  peca("  anchors.top: parent.top\n  anchors.left: parent.left\n  margin: 4\n  size: 110 110\n"),
  peca("  anchors.top: parent.top\n  anchors.right: parent.right\n  margin: 4\n  size: 110 110\n"),
  peca("  anchors.bottom: parent.bottom\n  anchors.left: parent.left\n  margin: 4\n  size: 110 110\n"),
  peca("  anchors.bottom: parent.bottom\n  anchors.right: parent.right\n  margin: 4\n  size: 110 110\n"),
}
for i, n in ipairs({ "se", "sd", "ie", "id" }) do cantos[i]:setImageSource(Pala.img .. "canto_" .. n) end
local selo = peca("  anchors.bottom: parent.bottom\n  anchors.right: parent.right\n  margin-bottom: 60\n  margin-right: 14\n  size: 160 160\n")
local cena
Pala.animar(function(t)
  -- com a tela estreita nao ha espaco ao lado do mapa: os enfeites somem para nao atrapalhar
  local on = cena ~= nil and cfg.fxMoldura and not cfg.limpo and mapa:getWidth() > 1100
  for _, w in ipairs(cantos) do mostrar(w, on) end
  mostrar(selo, on)
  if not on then return end
  if selo.cena ~= cena .. cfg.voc then
    selo.cena = cena .. cfg.voc
    selo:setImageSource(Pala.img .. (cena == "HUNT" and cfg.voc ~= "RP" and "emblema_" .. cfg.voc:lower() or CENAS[cena].emblema))
  end
  local rapido = Pala.emPvp and 170 or 900
  local cor, op = Pala.tintaHex(), CENAS[cena].brilho * (0.7 + 0.3 * math.sin(t / rapido))
  for _, w in ipairs(cantos) do w:setImageColor(cor) w:setOpacity(op) end
  selo:setImageColor(cor)
  selo:setOpacity(0.35 + (Pala.emPvp and 0.4 or 0.15) * (0.5 + 0.5 * math.sin(t / rapido + 1)))
end)

for _, w in ipairs(Pala.cartoes) do w:raise() end -- os cartoes ficam por cima dos enfeites

-- ---------------------------------------------------------------- particulas nas laterais do mapa
local FAIXA = 175
local particulas = {}
for i = 1, 16 do
  local p = { w = peca("  anchors.top: parent.top\n  anchors.left: parent.left\n  size: 16 16\n"), lado = i % 2 }
  Pala.vivo(function() p.w:setImageSource(Pala.i("faisca")) end)
  particulas[i] = p
end
Pala.animar(function(t)
  local L, A = mapa:getWidth(), mapa:getHeight()
  local on = cena ~= nil and cfg.fxParticulas and not cfg.limpo and L > 1100
  for i, p in ipairs(particulas) do
    mostrar(p.w, on)
    if on then
      local vy = CENAS[cena].vy
      if not p.y or p.y < -16 or p.y > A or p.sentido ~= (vy < 0) then
        local primeira = p.y == nil
        p.sentido, p.fase, p.v = vy < 0, math.random() * 6.28, 0.6 + math.random() * 0.8
        p.x = math.random(4, FAIXA) + (p.lado == 1 and L - FAIXA - 16 or 0)
        p.y = primeira and math.random(0, A) or vy < 0 and A - 4 or -10
      end
      p.y = p.y + vy * p.v
      local vida = vy < 0 and p.y / A or 1 - p.y / A
      p.w:setMarginLeft(math.max(0, math.min(L - 16, math.floor(p.x + math.sin(t / 700 + p.fase) * 9))))
      p.w:setMarginTop(math.max(0, math.floor(p.y)))
      p.w:setOpacity(math.max(0, math.min(1, vida * 1.2)) * (0.55 + 0.35 * math.sin(t / 240 + p.fase)))
    end
  end
end)

-- ---------------------------------------------------------------- transicao
local clarao = peca("  anchors.fill: parent\n  background-color: #ffffff\n")
local janela = peca("  anchors.top: parent.top\n  anchors.horizontalCenter: parent.horizontalCenter\n  size: 2 120\n  clipping: true\n\n  UIWidget\n    id: faixa\n    anchors.top: parent.top\n    anchors.horizontalCenter: parent.horizontalCenter\n    size: 760 120\n    phantom: true\n")
local emblema = peca("  anchors.top: parent.top\n  anchors.horizontalCenter: parent.horizontalCenter\n  size: 4 4\n")
local trans
local function saida(f) f = 1 - f return 1 - f * f * f end
local function salto(f) f = f - 1 return f * f * (2.7 * f + 1.7) + 1 end -- passa um pouco do tamanho e volta

local function emblemaDa(nome) -- na hunt, o simbolo e o da vocacao
  return nome == "HUNT" and cfg.voc ~= "RP" and "emblema_" .. cfg.voc:lower() or CENAS[nome].emblema
end
local function transicao(nova, curta, voc)
  janela.faixa:setImageSource(Pala.img .. (voc and "cena_" .. cfg.voc:lower() or CENAS[nova].cena))
  emblema:setImageSource(Pala.img .. (voc and (cfg.voc == "RP" and "emblema_hunt" or "emblema_" .. cfg.voc:lower()) or emblemaDa(nova)))
  -- em combate ela sai logo e fica no alto, para nao tapar o char
  trans = { t = now, dura = curta and 1500 or 2700, y = curta and 0.13 or 0.24, tema = Pala.temaDaCena(nova) }
end
Pala.animar(function(t)
  if not trans then return end
  local idade = t - trans.t
  if not trans.trocou then
    trans.trocou = true
    Pala.deslizarTinta(trans.tema)
    Pala.definirTema(trans.tema)
    if trans.dura > 2000 then Pala.explosao() end
  end
  if idade >= trans.dura then
    trans = nil
    mostrar(clarao, false) mostrar(janela, false) mostrar(emblema, false)
    return
  end
  local cor = Pala.tintaHex(1.1)
  local op = idade > trans.dura - 400 and (trans.dura - idade) / 400 or 1
  local flash = math.max(0, 0.42 * (1 - idade / 420))
  mostrar(clarao, flash > 0)
  clarao:setBackgroundColor(cor)
  clarao:setOpacity(flash)

  local topo = math.floor(mapa:getHeight() * trans.y)
  mostrar(janela, idade > 120)
  janela:setWidth(math.max(2, math.floor(760 * saida(math.max(0, math.min(1, (idade - 120) / 420))))))
  janela:setMarginTop(topo)
  janela:setOpacity(op)
  janela.faixa:setImageColor(cor)

  mostrar(emblema, true)
  local tam = math.max(4, math.floor(150 * salto(math.min(1, idade / 420)) * (1 + 0.02 * math.sin(idade / 90))))
  emblema:setWidth(tam)
  emblema:setHeight(tam)
  emblema:setMarginTop(math.max(0, topo + 60 - math.floor(tam / 2)))
  -- nasce no centro e desliza para a ponta da faixa
  local lado = math.min(250, math.floor(mapa:getWidth() / 2) - 85)
  emblema:setMarginRight(math.floor(2 * lado * saida(math.max(0, math.min(1, (idade - 200) / 420)))))
  emblema:setImageColor(cor)
  emblema:setOpacity(op)
end)

-- ---------------------------------------------------------------- qual cena vale agora
local combate = 0
local function decidir()
  if cfg.modo == "PVP" then return "PVP" end
  if cfg.autoCena and Pala.emPvp then combate = now + 5000 end
  if cfg.autoCena and now < combate then return "PVP" end
  return cfg.modo == "AFK" and "AFK" or "HUNT"
end
function Pala.aplicarCena(completa, voc)
  local nova = decidir()
  local antes = cena
  cena, Pala.cena = nova, nova
  if antes ~= nova or completa then transicao(nova, not completa, voc) end
end
macro(200, function()
  local nova = decidir()
  if cena == nil then cena, Pala.cena = nova, nova return end -- ao ligar, a abertura ja faz a festa
  if nova ~= cena then Pala.aplicarCena(false) end
end).palaTrava = true

-- ---------------------------------------------------------------- combo da hunt
local JANELA = 5000
local combo = setupUI([[
UIWidget
  anchors.top: parent.top
  anchors.right: parent.right
  margin-top: 58
  margin-right: 14
  size: 160 66
  phantom: true
  focusable: false

  UIWidget
    id: numero
    anchors.top: parent.top
    anchors.right: parent.right
    size: 160 26
    text-align: right
    font: sans-bold-16px
    color: #ffd97a
    phantom: true

  UIWidget
    id: nome
    anchors.top: numero.bottom
    anchors.right: parent.right
    size: 160 14
    text-align: right
    font: verdana-11px-antialised
    color: #c9b27a
    phantom: true

  UIWidget
    id: fundo
    anchors.top: nome.bottom
    anchors.right: parent.right
    margin-top: 4
    size: 120 4
    background-color: #1a1a20
    phantom: true

  UIWidget
    id: tempo
    anchors.top: fundo.top
    anchors.right: parent.right
    size: 120 4
    background-color: #d9a83a
    phantom: true
]], mapa)
combo:setVisible(false)
local n, ultimaKill, killsAntes, pulo = 0, -JANELA, Pala.kills or 0, 0
local MARCOS = { [50] = true, [100] = true, [250] = true, [500] = true }
local GRAUS = { { 500, "LENDARIO" }, { 250, "IMPARAVEL" }, { 100, "MASSACRE" }, { 50, "EM CHAMAS" }, { 0, "COMBO" } }
macro(150, function()
  local k = Pala.kills or 0
  if k < killsAntes then killsAntes = k end -- sessao zerada
  for _ = 1, k - killsAntes do
    n = n + 1
    if cfg.fxCombo and (MARCOS[n] or n % 1000 == 0) then Pala.conquista("COMBO x" .. n .. "!") end
  end
  if k > killsAntes then ultimaKill, pulo = now, now end
  killsAntes = k
  if n > 0 and now - ultimaKill > JANELA then
    if n > cfg.comboRecorde then
      cfg.comboRecorde = n
      if cfg.fxCombo and n >= 50 then Pala.aviso("Novo recorde de combo: x" .. n .. "!", "ok") end
    end
    n = 0
  end
end).palaTrava = true
Pala.animar(function(t)
  local on = cfg.fxCombo and not cfg.limpo and cena ~= "PVP" and n >= 3
  mostrar(combo, on)
  if not on then return end
  for _, g in ipairs(GRAUS) do
    if n >= g[1] then
      combo.nome:setText(g[2] .. (cfg.comboRecorde > 0 and "   recorde " .. cfg.comboRecorde or ""))
      break
    end
  end
  combo.numero:setText("x" .. n)
  combo.tempo:setWidth(math.max(1, math.floor(120 * math.max(0, 1 - (t - ultimaKill) / JANELA))))
  combo.numero:setMarginRight(math.floor(math.max(0, 1 - (t - pulo) / 250) * 10)) -- da um pulinho a cada kill
end)

-- ---------------------------------------------------------------- duelo: voce contra o player alvo
local duelo = setupUI([[
UIWidget
  anchors.top: parent.top
  anchors.horizontalCenter: parent.horizontalCenter
  margin-top: 32
  size: 440 52
  phantom: true
  focusable: false

  UIWidget
    id: eu
    anchors.top: parent.top
    anchors.left: parent.left
    margin-top: 5
    margin-left: 12
    size: 180 14
    text-align: left
    font: verdana-11px-antialised
    color: #ffffff
    phantom: true

  UIWidget
    id: ele
    anchors.top: parent.top
    anchors.right: parent.right
    margin-top: 5
    margin-right: 12
    size: 180 14
    text-align: right
    font: verdana-11px-antialised
    color: #ffc4bb
    phantom: true

  UIWidget
    id: vs
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    margin-top: 12
    size: 40 26
    text-align: center
    font: sans-bold-16px
    color: #ffffff
    phantom: true

  UIWidget
    id: fundoEu
    anchors.top: parent.top
    anchors.left: parent.left
    margin-top: 21
    margin-left: 12
    size: 180 9
    background-color: #2a1512
    phantom: true

  UIWidget
    id: vidaEu
    anchors.top: parent.top
    anchors.left: parent.left
    margin-top: 21
    margin-left: 12
    size: 180 9
    background-color: #4fae5b
    phantom: true

  UIWidget
    id: fundoEle
    anchors.top: parent.top
    anchors.right: parent.right
    margin-top: 21
    margin-right: 12
    size: 180 9
    background-color: #2a1512
    phantom: true

  UIWidget
    id: rastro
    anchors.top: parent.top
    anchors.right: parent.right
    margin-top: 21
    margin-right: 12
    size: 180 9
    background-color: #ffd0c8
    phantom: true

  UIWidget
    id: vidaEle
    anchors.top: parent.top
    anchors.right: parent.right
    margin-top: 21
    margin-right: 12
    size: 180 9
    background-color: #e05a4a
    phantom: true

  UIWidget
    id: placar
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    margin-top: 34
    size: 400 14
    text-align: center
    font: verdana-11px-antialised
    color: #d8d8e0
    phantom: true
]], mapa)
duelo:setImageSource(Pala.img .. "duelo")
duelo.vs:setText("VS")
duelo:setVisible(false)
local quem, eu, ele, rastro = nil, 180, 180, 180
Pala.animar(function(t)
  local a = cfg.fxDuelo and Pala.alvo() or nil
  if a and not a:isPlayer() then a = nil end
  mostrar(duelo, a ~= nil)
  Pala.duelando = a ~= nil
  if not a then quem = nil return end
  local meu, dele = hppercent(), a:getHealthPercent()
  if quem ~= a:getId() then
    quem, eu, ele, rastro = a:getId(), 1.8 * meu, 1.8 * dele, 1.8 * dele
    duelo.eu:setText(player:getName())
    duelo.ele:setText(a:getName())
  end
  eu = eu + (1.8 * meu - eu) * 0.3
  ele = ele + (1.8 * dele - ele) * 0.3
  rastro = math.max(ele, rastro + (ele - rastro) * 0.06) -- mostra quanto ele acabou de perder
  duelo.vidaEu:setWidth(math.max(1, math.floor(eu)))
  duelo.vidaEle:setWidth(math.max(1, math.floor(ele)))
  duelo.rastro:setWidth(math.max(1, math.floor(rastro)))
  duelo.vidaEu:setBackgroundColor(meu > 60 and "#4fae5b" or meu > 30 and "#d9a030" or "#e05a4a")
  duelo.vs:setOpacity(0.65 + 0.35 * math.sin(t / 140))
  local dif = meu - dele
  local final = cfg.pvpFinal and dele <= cfg.pvpFinalHp
  duelo.placar:setText(meu .. "%   " .. (final and "FINALIZAR!" or dif >= 0 and "vantagem +" .. dif or "PERIGO " .. dif) .. "   " .. dele .. "%   " .. getDistanceBetween(pos(), a:getPosition()) .. " sqm")
  duelo.placar:setColor(final and "#ffd97a" or dif >= 0 and "#8fe39a" or "#ff7a6a")
end)
