-- ORGANIZAR: monta as abas depois que tudo carregou. So muda a arrumacao; cada opcao continua sendo a mesma.
-- * poucos grupos por aba, um aberto de cada vez, com "ligados/total" no titulo
-- * o ajuste fino de cada opcao fica atras do botao ... da propria linha
-- * o que quase ninguem mexe fica em MOSTRAR AVANCADO
-- pecas: s: interruptor  k: slider  i: itens  t: tecla  b: botao  c:Secao:n = peca n da secao antiga  x:Secao = o resto dela
--        r:n = peca solta n da aba (scripts originais)  r:* = todas as outras soltas
local ABAS = {
  { "Main", "Cura e ataque", {
    { "Cura", {
      { "s:cura", "Curar com magia", sub = { "k:hpLeve", "k:hpForte", "k:hpCritico" } },
      { "s:potion", "Usar potion", sub = { "i:potHpItem", "c:Potions:4", "k:potHp", "k:potMp" } },
      { "s:sio", "Curar a nave", voc = "ED", sub = { "k:sioHp" } },
      { "s:potarAliado", "Potar a nave", sub = { "k:potarHp", "k:potarMp" } },
      { "s:curaGrupo", "Cura em grupo", voc = "ED", sub = { "k:curaGrupoHp" } },
      { "s:utamo", "Utamo vita", voc = "ED MS" },
      { "s:antiParalyze", "Tirar paralyze" },
      { "s:limpar", "Tirar fogo e veneno" },
    } },
    { "Ataque", {
      { "s:magias", "Usar magias", sub = { "k:manaMin" } },
      { "s:area", "Magias de area", sub = { "k:minMobs" } },
      { "s:exeta", "Exeta res", voc = "EK", sub = { "s:exetaIr" } },
      { "s:runa", "SD e Mega SD" },
      { "s:runaArea", "Runas de area" },
      { "s:antiRed", "Protecao de red" },
      { "s:atacarPlayer", "Magia em player" },
    } },
    { "Velocidade", {
      { "s:haste", "Haste sempre" },
      { "s:bugmap", "Correr (WASD)", sub = { "k:bugmapDist", "k:bugmapVolta", "t:teclaBugmap" } },
      { "s:utito", "Utito na luta", sub = { "k:utitoHp" } },
      { "s:utura", "Utura na luta" },
    } },
    { "Ajustes finos", adv = true, {
      { "s:vocAuto", "Detectar vocacao" }, { "s:infinito", "Itens infinitos" }, { "s:aprender", "Medir dano" },
      { "s:alvoAuto", "Alvo inteligente" }, { "s:treino", "Treinar ML", sub = { "k:treinoMp" } }, { "s:limpo", "Tela limpa" },
    } },
    { "Atualizacao", { { "x:Atualizacao" } } },
    { "Dano medido", adv = true, { { "x:Dano medido" } } },
  } },
  { "Util", "Loot, gold e itens", {
    { "Vender e guardar", {
      { "s:sellall", "Vender loot", sub = { "k:sellSeg" } },
      { "s:depositar", "Depositar gold", sub = { "k:depMin" } },
      { "s:lootJogar", "Jogar fora o que nao vende" },
      { "s:lootAuto", "Auto loot da hunt", sub = { "k:lootMax", "k:lootValorMin", "x:Auto loot por hunt" } },
    } },
    { "Nunca vender", { { "x:Nunca vender" } } },
    { "Comida e buffs", {
      { "s:comida", "Comer food" }, { "s:bless", "Bless ao logar" }, { "s:boost", "Potion de exp" },
      { "s:stamina", "Encher stamina", sub = { "k:staminaH" } }, { "s:semPotion", "Sem potion: volta" },
    } },
    { "Equipamento", {
      { "s:ssa", "Amuleto (SSA)", sub = { "k:ssaHp", "k:ssaVolta", "i:ssaItem" } },
      { "s:ring", "Anel", sub = { "k:ringHp", "k:ringVolta", "i:ringItem" } },
      { "s:ammo", "Municao", sub = { "k:ammoMin" } },
      { "s:abrirBp", "Abrir BP ao logar" },
    } },
    { "Reset", { { "x:Reset" } } },
    { "Relatorio", { { "x:Relatorio" } } },
    { "Aparencia", {
      { "x:Visual e efeitos:1" }, { "s:clienteTyr", "Client no tema" }, { "s:hud", "Painel na tela" },
      { "s:sessaoHud", "Cartao da sessao" }, { "s:radar", "Radar de players" }, { "s:rivaisHud", "Top 3 dos rivais" }, { "s:fxPlacar", "Vitoria e derrota" }, { "s:autoCena", "Tela muda no PvP" },
    } },
    { "Mais efeitos", adv = true, { { "s:fxMana", "Borda de mana", sub = { "k:fxManaPct" } }, { "x:Visual e efeitos" }, { "s:abrirDentro", "Abrir BPs de dentro" } } },
    { "Ranking de caves", adv = true, { { "x:Melhores caves" } } },
    { "Castle (regra 15)", adv = true, { { "x:Castle 24h (regra 15)" } } },
    { "Outros", adv = true, { { "r:*" } } },
  } },
  { "Cave", "Hunt e modo AFK", {
    { nil, { { "c:Modo AFK:1" } } },
    { "Como cacar", { { "x:Como cacar" } } },
    { "Escolher a hunt", {
      { "s:autoCave", "Melhor hunt sozinho" }, { "p:focoHunt" }, { "b:TESTAR HUNTS NOVAS" }, { "s:testarHunts", "Testar conforme o level" }, { "r:1" }, { "x:Melhores hunts" },
    } },
    { "Modo task", { { "x:Modo task" } } },
    { "Bosses", { { "x:Bosses" } } },
    { "Modo AFK", {
      { "s:afk", "Ir e voltar sozinho", sub = { "s:afkSemBless" } },
      { "k:limiteMortes" }, { "k:limitePausa" }, { "s:vigia", "Destravar sozinho" },
      { "s:evitarCheia", "Fugir de hunt cheia" },
      { "s:staminaAuto", "Comprar stamina", sub = { "k:staminaMin", "k:staminaMaxDia" } }, { "s:voltaStamina", "Parar sem stamina", sub = { "k:voltaStaminaH" } },
      { "b:Ir para a cave agora", par = "b:Cancelar", "Ir agora", "Cancelar" },
    } },
    { "Alarmes", { { "s:pkAlarme", "Fui atacado" }, { "s:playerAlarme", "Player na tela" } } },
    { "Criar caminho novo", adv = true, { { "x:Modo AFK" } } },
    { "Regras da escolha", adv = true, { { "k:trocaMin" }, { "k:naveOusadia" }, { "k:naveTroca" } } },
    { "CaveBot e Target originais", adv = true, { { "r:*" } } },
  } },
  { "PVP", "Briga com player", {
    { "Cacar player", {
      { "p:cacaNome" }, { "b:CACAR PLAYER" }, { "s:cacaSemCaveira", "Bater sem caveira", sub = { "k:cacaMin" } }, { "s:setaExiva", "Setas do exiva" }, { "x:Cacar player" },
    } },
    { nil, { { "b:PARAR MW" }, { "b:IGNORAR ALVO" }, { "x:Ignorar" }, { "x:Aliados" } } },
    { "Revidar PK", {
      { "s:revide", "Nave toda no PK", sub = { "s:revideMatar", "s:revideSolo", "k:ignorarMin" } }, { "x:Revidar PK" },
      { "s:maoFechada", "Mao fechada no PVP" },
      { "s:cerco", "Cercar com MW", sub = { "k:cercoHp", "s:cercoWg", "s:cercoPvp" } },
      { "s:paraEquipe", "Paralyze" }, { "s:pvpChutar", "Chutar alvo parado", sub = { "k:chuteMs" } }, { "s:comboJunto", "Golpe junto" }, { "x:Cerco em equipe" },
    } },
    { "Acerto de contas", { { "x:Acerto de contas (hoje)" } } },
    { "Defesa", {
      { "s:eRing", "ENERGY RING", sub = { "s:eRingHunt" } },
      { "s:pvpCura", "Cura mais forte", sub = { "k:pvpHp", "k:pvpForte" } },
      { "s:pvpEquip", "SSA e ring antes", sub = { "k:pvpEquipHp" } },
      { "s:pvpAntiPush", "Anti-push" },
    } },
    { "Ataque", {
      { "s:pvpTravar", "Grudar no alvo" }, { "s:pvpFraco", "Focar o mais fraco" },
      { "s:pvpFinal", "Finalizar", sub = { "k:pvpFinalHp" } },
      { "s:pvpCorrer", "Correr na frente" }, { "s:pvpKite", "Manter distancia", sub = { "k:pvpKiteDist" } },
    } },
    { "Teclas", { { "x:Teclas rapidas" } } },
    { "Sozinho, sem nave", adv = true, { { "s:pvpParalyze", "Paralyze na fuga" }, { "s:pvpMwFuga", "MW na fuga" } } },
    { "Scripts originais", adv = true, { { "r:*" } } },
  } },
  { "Nave", "Seus MCs juntos", {
    { nil, {
      { "c:Nave (seus MCs):1" },
      { "b:SOU O LIDER" },
      { "b:CADA UM NA SUA: DESLIGADO" },
      { "b:COMBO AGORA" },
      { "b:Follow", par = "b:Ataque" },
      { "b:CHAMAR MCs DE VOLTA" },
      { "s:naveAceita", "Este char participa" },
    } },
    { "Quem entra", { { "x:Quem entra na nave" }, { "b:Selecionar todos", par = "b:Tirar todos", "Todos", "Nenhum" } } },
    { "Duas naves", { { "x:Duas naves" } } },
    { "Quem bate no player", { { "x:Quem bate no player" }, { "b:REFORCO: DESLIGADO" } } },
    { "Comandos", {
      { "b:Formar party" },
      { "b:LOGAR TODOS", par = "b:DESLOGAR MCS", "Logar", "Sair MCs" },
    } },
    { "Como a nave age", {
      { "s:naveSoShare", "So quem divide exp" }, { "s:naveParty", "Party com shared" }, { "s:naveVolta", "Buscar quem morreu" },
      { "s:naveFila", "Fila indiana" }, { "s:naveEspera", "Lider espera", sub = { "k:naveEsperaDist" } }, { "s:naveMonstros", "MC bate em bicho" },
      { "s:naveForcar", "Area na nave", sub = { "k:naveForcarHp" } },
    } },
    { "Combo", adv = true, { { "s:comboSd", "Sempre com SD" } } },
    { "Quantos MCs", adv = true, { { "x:Quantos MCs" } } },
    { "Ajustes finos", adv = true, { { "x:Ajustes da nave" } } },
    { "Teclas", adv = true, { { "x:Teclas da nave" } } },
  } },
  { "Tools", "Varios PCs numa nave so", {
    { nil, { { "x:Naves da party" } } },
    { "Cadastrar nick do amigo", { { "s:amigos", "Ligado neste char" }, { "c:Jogar com amigos:2" }, { "c:Jogar com amigos:3" }, { "b:ADICIONAR AMIGO" },
      { "c:Jogar com amigos:5" }, { "c:Jogar com amigos:6" }, { "c:Jogar com amigos:7" }, { "c:Jogar com amigos:8" }, { "c:Jogar com amigos:9" }, { "c:Jogar com amigos:10" } } },
    { "Na briga", { { "s:amigoPk", "PK em um: todos" }, { "s:amigoSemCaveira", "Bater sem caveira" } } },
    { "Sem montar nave", adv = true, { { "b:QUEM MANDA: EU" }, { "s:amigoSegue", "Seguir quem manda" }, { "s:amigoAtaque", "Atacar o alvo dele" }, { "s:amigoCombo", "Combo junto" }, { "s:amigoEspera", "Esperar o amigo" } } },
    { "Scripts originais", adv = true, { { "r:*" } } },
  } },
}

if type(cfg.abertas) ~= "table" then cfg.abertas = {} end
if type(cfg.avancado) ~= "table" then cfg.avancado = {} end

local function nova(otml, pai) return setupUI(otml, pai) end
local PILHA = [[
Panel
  layout:
    type: verticalBox
    fit-children: true
]]
local COR_ABA = { Main = "#7ab9ff", Util = "#ffd97a", Cave = "#5fd070", PVP = "#ff5a48", Nave = "#7ab9ff", Tools = "#8a8a96" } -- a mesma cor das colunas do MENU
local contadores = {} -- titulo -> chaves dos interruptores

local function montar(aba, desc, grupos)
  local pai = getTab(aba)
  local porNome = {} -- a marca fica no widget (odinUsada): o client devolve uma referencia nova a cada consulta, nao serve de chave de tabela
  for _, c in ipairs(Pala.caixasUI) do
    if c.aba:lower() == aba:lower() then
      c.pecas = c.box:getChildren()
      porNome[c.nome] = c
      c.head.odinMinha, c.box.odinMinha = true, true
    end
  end
  -- primeiro reserva o que tem lugar certo; "x:" fica com o resto
  local function achar(id)
    local tipo, nome, n = id:match("^(%a):(.-):?(%d*)$")
    if tipo == "c" or tipo == "x" and n ~= "" then local c = porNome[nome] return c and c.pecas[tonumber(n)] end
    if tipo == "p" then return Pala.pecasUI["c:" .. nome] end
    if tipo == "b" then return Pala.botoesUI[id:sub(3)] end
    return Pala.pecasUI[id]
  end
  local soltas = {}
  for _, w in ipairs(pai:getChildren()) do if not w.odinMinha and not w.odinFixa then table.insert(soltas, w) end end
  local function reservar(id)
    if id:find("^r:%d") then local w = soltas[tonumber(id:sub(3))] if w then w.odinUsada = true end return end
    local w = achar(id)
    if w then w.odinUsada = true end
  end
  for _, g in ipairs(grupos) do
    for _, it in ipairs(g[2]) do
      reservar(it[1])
      if it.par then reservar(it.par) end
      for _, s in ipairs(it.sub or {}) do reservar(s) end
    end
  end

  local texto = Pala.textoEm(pai, desc)
  local avancados, titulos = {}, {}
  local function por(id, onde) -- devolve o widget colocado
    if id == "r:*" then
      for _, w in ipairs(soltas) do if not w.odinUsada then w.odinUsada = true w:setParent(onde) end end
      return
    end
    if id:find("^r:%d") then local w = soltas[tonumber(id:sub(3))] if w then w:setParent(onde) end return w end
    if id:find("^x:") and not id:find(":%d+$") then
      local c = porNome[id:sub(3)]
      for _, w in ipairs(c and c.pecas or {}) do if not w.odinUsada then w.odinUsada = true w:setParent(onde) end end
      return
    end
    local w = achar(id)
    if w then w:setParent(onde) end
    return w
  end

  for _, g in ipairs(grupos) do
    local nome, itens = g[1], g[2]
    local caixa, chave = nil, aba .. ":" .. tostring(nome)
    if nome then
      local head = nova([[
TyrSecao
  UIWidget
    id: faixa
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: 4
    phantom: true

  UIWidget
    id: seta
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    margin-right: 9
    width: 10
    height: 10
    phantom: true

  UIWidget
    id: conta
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    margin-right: 26
    width: 30
    height: 14
    font: verdana-11px-antialised
    text-align: right
    color: #8f8f99
    phantom: true
]], pai)
      head:setText(nome)
      head.faixa:setBackgroundColor(COR_ABA[aba] or "#8a8a96")
      caixa = nova(PILHA, pai)
      local t = { nome = nome, head = head, caixa = caixa, adv = g.adv }
      table.insert(titulos, t)
      if g.adv then table.insert(avancados, t) end
      contadores[chave] = { head = head, chaves = {} }
    else caixa = nova(PILHA, pai) end

    for _, it in ipairs(itens) do
      local linha = caixa
      if it.voc or it.sub then linha = nova(PILHA, caixa) end
      if it.par then
        local dupla = nova([[
Panel
  height: 24
  layout:
    type: grid
    cell-size: 86 22
    cell-spacing: 3
    num-columns: 2
]], linha)
        local a, b = por(it[1], dupla), por(it.par, dupla)
        if a and it[2] then a:setText(it[2]) end
        if b and it[3] then b:setText(it[3]) end
      else
        local w = por(it[1], linha)
        if w and it[2] then w:setText(it[2]) end
        local key = it[1]:match("^s:(.+)$")
        if key and nome then table.insert(contadores[chave].chaves, { key = key, voc = it.voc }) end
        if w and it.sub then
          local detalhe = nova([[
Panel
  margin-left: 6
  layout:
    type: verticalBox
    fit-children: true
]], linha)
          for _, s in ipairs(it.sub) do por(s, detalhe) end
          detalhe:setVisible(false)
          nova([[
TyrMini
  id: mais
  anchors.right: parent.right
  anchors.verticalCenter: parent.verticalCenter
  margin-right: 38
  width: 20
  height: 15
]], w)
          w.mais:setText("...")
          w.mais:setTooltip("Ajustes desta opcao")
          w.mais.onClick = function() detalhe:setVisible(not detalhe:isVisible()) return true end
        end
      end
      if it.voc then
        local function ver() linha:setVisible(it.voc:find(cfg.voc) ~= nil) end
        ver()
        table.insert(Pala.aoTrocarVoc, ver)
      end
    end
  end

  -- um grupo aberto por vez
  if cfg.abertas[aba] == nil then cfg.abertas[aba] = titulos[1] and not grupos[#grupos].fechado and titulos[1].nome or "" end
  local botaoAdv
  local function mostrar()
    local adv = cfg.avancado[aba] == true
    for _, t in ipairs(titulos) do
      local aberto = cfg.abertas[aba] == t.nome and (adv or not t.adv)
      t.head:setVisible(adv or not t.adv)
      t.head.seta:setImageSource(Pala.img .. (aberto and "seta_on" or "seta_off"))
      t.caixa:setVisible(aberto)
      t.head.faixa:setWidth(aberto and 7 or 4)
    end
    if botaoAdv then botaoAdv:setText(adv and "Esconder avancado" or "Mostrar avancado") end
  end
  for _, t in ipairs(titulos) do
    t.head.onClick = function()
      cfg.abertas[aba] = cfg.abertas[aba] ~= t.nome and t.nome or ""
      mostrar()
    end
  end
  if #avancados > 0 then
    botaoAdv = nova([[
UIWidget
  height: 20
  margin-top: 8
  font: verdana-11px-antialised
  text-align: center
  color: #7d7d88

  $hover:
    color: #d8d8e0
]], pai)
    botaoAdv.onClick = function() cfg.avancado[aba] = not cfg.avancado[aba] mostrar() end
    -- os avancados ficam depois do botao
    for _, t in ipairs(avancados) do
      t.head:setParent(pai) t.caixa:setParent(pai)
      pai:moveChildToIndex(t.head, pai:getChildCount())
      pai:moveChildToIndex(t.caixa, pai:getChildCount())
    end
  end
  mostrar()
  Pala.gruposUI = Pala.gruposUI or {}
  Pala.gruposUI[aba] = function(g) -- abre um grupo e devolve o titulo dele, para o menu fazer piscar
    local head
    for _, t in ipairs(titulos) do if t.nome == g then head = t.head if t.adv then cfg.avancado[aba] = true end end end
    cfg.abertas[aba] = g
    mostrar()
    return head
  end
  -- secoes antigas: o que sobrou dentro delas vai para o fim, para nada se perder
  for _, c in pairs(porNome) do
    for _, w in ipairs(c.pecas) do
      if not w.odinUsada and #avancados > 0 then w:setParent(avancados[#avancados].caixa) w.odinUsada = true end
    end
    c.head:destroy()
    c.box:destroy()
  end
end

function Pala.textoEm(pai, t)
  local w = nova([[
UIWidget
  margin-top: 3
  margin-bottom: 1
  height: 15
  font: verdana-11px-antialised
  text-align: center
  color: #8f8f99
  phantom: true
]], pai)
  local _, n = t:gsub("\n", "")
  w:setHeight(15 + n * 13)
  w:setText(t)
  return w
end

for _, a in ipairs(ABAS) do
  local ok, err = pcall(montar, a[1], a[2], a[3])
  if not ok then warn("Aba " .. a[1] .. " ficou no formato antigo: " .. tostring(err)) end
end

-- a aba Tools quase vazia virou a aba PARTY
pcall(function()
  local t = tabs:getTab("Tools")
  t:setText("Party")
  t:setWidth(t:getTextSize().width + t:getPaddingLeft() + t:getPaddingRight())
end)
Pala.gruposUI.Party, Pala.gruposUI.Tools = Pala.gruposUI.Tools, nil

-- "ligados/total" no titulo de cada grupo
macro(800, function()
  for _, c in pairs(contadores) do
    if #c.chaves > 0 and c.head:isVisible() then
      local on, n = 0, 0
      for _, x in ipairs(c.chaves) do
        if not x.voc or x.voc:find(cfg.voc) then n = n + 1 if cfg[x.key] then on = on + 1 end end
      end
      local t = on .. "/" .. n
      if c.head.conta:getText() ~= t then c.head.conta:setText(t) c.head.conta:setColor(on > 0 and "#7fcf8b" or "#8f8f99") end
    end
  end
end).palaTrava = true
