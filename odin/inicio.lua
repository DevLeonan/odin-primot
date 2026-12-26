-- TOPO DA ABA MAIN: marca e modos prontos
Pala.usarAba("Main")
local topo = setupUI([[
UIWidget
  height: 52

  UIWidget
    id: marca
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    width: 176
    height: 50
    phantom: true

  UIWidget
    id: brilho
    anchors.top: marca.top
    anchors.left: marca.left
    margin-top: 5
    margin-left: 7
    width: 40
    height: 40
    phantom: true
]])
local function marca() topo.marca:setImageSource(Pala.img .. "marca_" .. cfg.voc:lower()) end
marca()
table.insert(Pala.aoTrocarVoc, marca)
Pala.vivo(function() topo.brilho:setImageSource(Pala.i("brilho")) end)
Pala.animar(function() topo.marca:setImageColor(Pala.tintaHex()) end)
Pala.animar(function(t) topo.brilho:setOpacity(cfg.fxBrilho and 0.35 + 0.35 * math.sin(t / 600) or 0) end)

-- vocacao: um clique troca magias, rotacao, cura, pocoes, alvo e visual
local linhaVoc = setupUI([[
UIWidget
  height: 45

  TyrMini
    id: EK
    anchors.left: parent.left
    anchors.top: parent.top
    margin-left: 1
    width: 43
    height: 43
    text-align: bottom

  TyrMini
    id: RP
    anchors.left: EK.right
    anchors.top: parent.top
    margin-left: 2
    width: 43
    height: 43
    text-align: bottom

  TyrMini
    id: ED
    anchors.left: RP.right
    anchors.top: parent.top
    margin-left: 2
    width: 43
    height: 43
    text-align: bottom

  TyrMini
    id: MS
    anchors.left: ED.right
    anchors.top: parent.top
    margin-left: 2
    width: 43
    height: 43
    text-align: bottom
]])
local icones = {}
for _, v in ipairs(ORDEM_VOC) do
  local w = linhaVoc[v]
  w:setText(v)
  w:setTooltip(VOCS[v].nome .. ": troca magias, rotacao, cura, pocoes, alvo e visual")
  local ic = setupUI("UIWidget\n  anchors.top: parent.top\n  anchors.horizontalCenter: parent.horizontalCenter\n  margin-top: 2\n  size: 28 28\n  phantom: true\n", w)
  ic:setImageSource(Pala.img .. "voc_" .. v:lower())
  icones[v] = ic
  w.onClick = function()
    Pala.trocarVoc(v)
    if Pala.vocReal() and Pala.vocReal() ~= v then
      Pala.aviso("Este char e " .. VOCS[Pala.vocReal()].nome .. ": as magias de " .. VOCS[v].nome .. " nao vao sair.", "perigo")
    end
  end
end
local function pintarVoc()
  for _, v in ipairs(ORDEM_VOC) do
    local on = cfg.voc == v
    linhaVoc[v]:setBorderColor(on and Pala.cor("#ffd97a") or "#3f3f4a")
    linhaVoc[v]:setColor(on and Pala.cor("#ffd97a") or "#a9a9b5")
    icones[v]:setImageColor(on and Pala.cor("#ffd97a") or "#8f8f99")
  end
end
Pala.vivo(pintarVoc)
table.insert(Pala.aoTrocarVoc, pintarVoc)

-- cada modo liga e desliga um conjunto de opcoes de uma vez
local MODOS = {
  { "HUNT", { cura = true, potion = true, haste = true, antiParalyze = true, magias = true, area = true, antiRed = true, pvpKite = false, pvpTravar = false, pvpFraco = false } },
  { "PVP", { cura = true, potion = true, haste = true, antiParalyze = true, magias = true, area = false, antiRed = true, atacarPlayer = true, pvpCura = true, pvpFinal = true, pvpTravar = true, alvoAuto = false, cercoPvp = true } },
  { "AFK", { cura = true, potion = true, haste = true, antiParalyze = true, magias = true, area = true, antiRed = true, afk = true, vigia = true, pkAlarme = true, semPotion = true, pvpKite = false, pvpTravar = false, pvpFraco = false } },
}
local barra = setupUI([[
UIWidget
  height: 25

  TyrMini
    id: m1
    anchors.left: parent.left
    anchors.top: parent.top
    margin-left: 1
    width: 57
    height: 23

  TyrMini
    id: m2
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: parent.top
    width: 57
    height: 23

  TyrMini
    id: m3
    anchors.right: parent.right
    anchors.top: parent.top
    margin-right: 1
    width: 57
    height: 23
]])
local linhaVer = setupUI("UIWidget\n  height: 15\n  font: verdana-11px-antialised\n  text-align: center\n  color: #8f8f99\n")
linhaVer:setText("versao " .. tostring(OdinVersao) .. (OdinSeguro and "  MODO SEGURO" or ""))
linhaVer:setTooltip("Versao do ODIN que esta rodando neste PC")
topo.odinFixa, linhaVoc.odinFixa, barra.odinFixa, linhaVer.odinFixa = true, true, true, true -- ficam no alto da aba
local botoes = { barra.m1, barra.m2, barra.m3 }
local function pintar()
  for i, m in ipairs(MODOS) do
    local on = cfg.modo == m[1]
    botoes[i]:setBorderColor(on and Pala.cor("#ffd97a") or "#3f3f4a")
    botoes[i]:setColor(on and Pala.cor("#ffd97a") or "#a9a9b5")
  end
end
for i, m in ipairs(MODOS) do
  botoes[i]:setText(m[1])
  botoes[i]:setTooltip("Liga de uma vez as opcoes de " .. m[1])
  botoes[i].onClick = function()
    cfg.modo = m[1]
    for key, valor in pairs(m[2]) do
      cfg[key] = valor
      Pala.refresh(key)
    end
    if m[1] == "PVP" then
      CaveBot.setOff()
      TargetBot.setOff()
    end
    pintar()
    if Pala.aplicarCena then Pala.aplicarCena(true) else Pala.aviso("Modo " .. m[1] .. " ligado.", "ok") end
  end
end
Pala.vivo(pintar)
Pala.switch("vocAuto", "Detectar vocacao", "Ao entrar com outro char, descobre a vocacao e ajusta tudo sozinho")
Pala.switch("limpo", "Tela limpa", "Esconde os cartoes e enfeites do jogo. Em combate com player o radar e o duelo aparecem")
