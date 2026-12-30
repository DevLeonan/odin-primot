-- NUCLEO: configuracao salva, componentes de tela e controle de cooldown das magias
Pala = {}

local defaults = {
  -- cura
  cura = true, hpLeve = 92, hpForte = 75, hpCritico = 45,
  potion = true, potHp = 70, potMp = 60, potHpItem = 0, potMpItem = 0, utura = false,
  -- ataque
  magias = false, area = true, minMobs = 3, antiRed = true, atacarPlayer = true,
  manaMin = 25, runa = false, runaArea = false, alvoAuto = false,
  -- suporte
  haste = true, antiParalyze = true, utito = false, utitoHp = 85,
  -- equipamento
  ssa = false, ssaHp = 45, ssaVolta = 80, ssaItem = 3081, amuletoNormal = 0,
  ring = false, ringHp = 50, ringVolta = 85, ringItem = 3048, ringNormal = 0,
  ammo = true, ammoMin = 40, ammoId = 0,
  -- utilidades
  comida = true, sellall = false, sellSeg = 10, depositar = false, depMin = 10,
  stamina = false, staminaH = 16, boost = false, bless = false, hud = true, painelX = 10, painelY = 40, painelMin = false, semPotion = false,
  -- reset
  resets = 0, avisoReset = true,
  -- afk
  afk = false, limiteMortes = 3, limitePausa = 0, afkMax = 3, afkSemBless = false,
  -- piloto automatico
  autoCave = false, autoReset = false, vigia = true, voltaStamina = false, voltaStaminaH = 14,
  pkAlarme = true, pkEspera = 10, playerAlarme = false, raros = "", vendaTravada = false,
  -- itens que nunca podem ser vendidos (arrastados)
  protegidos = {},
  -- pvp
  pvpCura = true, pvpHp = 92, pvpForte = 88, pvpTravar = false, pvpFraco = false,
  pvpFinal = true, pvpFinalHp = 25, pvpKite = false, pvpKiteDist = 4, pvpAntiPush = false,
  teclaAlvo = "", teclaMwFrente = "", teclaMwTras = "", teclaWgFrente = "", teclaParalyze = "", teclaSd = "", teclaPausa = "",
  -- efeitos
  fxAvisos = true, fxPerigo = true, fxAlvo = true, fxAbertura = true, fxBrilho = true, fxOutfit = false, fxReflexo = true, fxFaiscas = true, fxMana = false, fxManaPct = 20,
  tema = "dourado", fxPlacar = true, setaExiva = true, rivaisHud = true, sessaoHud = true, sessaoX = 10, sessaoY = 390, sessaoMin = false,
  radar = true, radarX = 5000, radarY = 40, radarMin = false, frags = 0, fragsDia = "", abates = 0,
  revide = true, revideMatar = true, pvpCorrer = true, revideSolo = false, cerco = true, cercoPvp = false, cercoHp = 100, cercoWg = true, paraEquipe = true, comboJunto = true, pvpParalyze = false, pvpMwFuga = false, pvpEquip = false, pvpEquipHp = 80, teclaPanico = "",
  abrirBp = true, abrirDentro = false,
  bugmap = false, bugmapDist = 6, teclaBugmap = "",
  infinito = true, clienteTyr = true,
  autoCena = true, fxParticulas = true, fxMoldura = true, fxCombo = true, fxDuelo = true, limpo = false, comboRecorde = 0,
  voc = "RP", vocAuto = true, aprender = true, utamo = false, curaGrupo = false, curaGrupoHp = 75,
  modo = "",
  -- treino
  treino = false, treinoMp = 95,
  -- castle
  castleTrava = true, castles = {}, pausa = false,
}
if type(storage.pala) ~= "table" then storage.pala = {} end
cfg = storage.pala
local charNovo = cfg.cura == nil
for k, v in pairs(defaults) do
  if cfg[k] == nil then cfg[k] = v end
end

-- O QUE VEM PRONTO NO PACOTE (odin/padrao.json): caminhos do templo, medicoes das hunts e os ajustes de cada vocacao.
-- Pacote novo: as medicoes novas entram mesmo em char que ja usava uma versao antiga. Os ajustes so entram em char novo,
-- ou uma unica vez em quem ja usava, quando o pacote traz um modelo novo (forcar = nome do modelo)
do
  local ok, d = pcall(function() return json.decode(g_resources.readFileContents(configDir .. "/odin/padrao.json")) end)
  if ok and type(d) == "table" and (d.versao and cfg.padraoVer ~= d.versao or not cfg.padraoLido) then
    cfg.padraoLido, cfg.padraoVer = true, d.versao
    local aplicar = charNovo or d.forcar and cfg.padraoModelo ~= d.forcar
    if aplicar then cfg.padraoModelo = d.forcar end
    if type(cfg.rotas) ~= "table" then cfg.rotas = {} end
    if type(cfg.medidas) ~= "table" then cfg.medidas = {} end
    for k, v in pairs(d.rotas or {}) do if cfg.rotas[k] == nil or aplicar then cfg.rotas[k] = v end end
    for k, v in pairs(d.medidas or {}) do
      local m = cfg.medidas[k]
      if m == nil or m.motivo ~= "ok" and (v.quando or 0) > (m.quando or 0) then cfg.medidas[k] = v end
    end
    if aplicar then
      for k, v in pairs(d.ajustes or {}) do cfg[k] = v end
      if type(cfg.perfis) ~= "table" then cfg.perfis = {} end
      for voc, p in pairs(d.perfis or {}) do cfg.perfis[voc] = p end
      for k, v in pairs(cfg.perfis[cfg.voc] or {}) do if k ~= "target" then cfg[k] = v end end
    end
  end
end

-- cavebot: anda com vida >= 50%, sem exigir mana (so na primeira vez; depois vale o que voce ajustar)
if not cfg.caveAjustada2 then
  cfg.caveAjustada2 = true
  if type(storage.caveBot) ~= "table" then storage.caveBot = {} end
  storage.caveBot.forceHPandMPRefill = { hp = 50, mp = 0, enabled = true }
end

-- valor em uso: no PvP a cura fica mais forte
function Pala.v(key)
  if Pala.emPvp and cfg.pvpCura then
    if key == "potHp" then return math.max(cfg.potHp, cfg.pvpHp) end
    if key == "hpForte" then return math.max(cfg.hpForte, cfg.pvpForte) end
    if key == "hpLeve" then return math.max(cfg.hpLeve, cfg.pvpForte) end
  end
  return cfg[key]
end

-- aviso de lentidao de macro e coisa de programador: vai para um arquivo, nao para a tela
if type(warning) == "function" then
  local avisar = warning
  warning = function(t, ...)
    if type(t) == "string" and t:find("^Slow macro") then if Pala.arquivo then Pala.arquivo("lento.txt", t) end return end
    return avisar(t, ...)
  end
end

-- tipo: nil (dourado), "perigo" ou "ok". efeitos.lua troca isto pelo aviso animado
function Pala.aviso(text) modules.game_textmessage.displayGameMessage("[ODIN] " .. text) end

-- ---------------------------------------------------------------- magias
-- A tabela SPELLS fica em vocacoes.lua (level, mana, grupo e recarga vindos do servidor)
local spellReady, groupReady, refused = {}, {}, {}
local groupStart = {}
function Pala.recarga(g) -- 0 a 1; 1 = pronto
  local fim, ini = groupReady[g] or 0, groupStart[g] or 0
  if fim <= now or fim <= ini then return 1 end
  return math.max(0, math.min(1, (now - ini) / (fim - ini)))
end
local last = nil
local depoisDaRuna = -1e9 -- a runa trava as magias de ataque: a especial tambem

function Pala.canCast(words, reserve)
  local s = SPELLS[words]
  if s and (Pala.exivaQuer or 0) > now and (s.g ~= 2 or hppercent() >= 65) then return false end -- a vez e do exiva da caca
  return s and lvl() >= s.lvl and mana() >= s.mana + (reserve or 0)
    and (spellReady[words] or 0) <= now and (groupReady[s.g] or 0) <= now and (s.g ~= 1 and s.g ~= 4 or now >= depoisDaRuna)
end

function Pala.cast(words, reserve, nome) -- nome: magia que mira num player, como o exura sio
  if not Pala.canCast(words, reserve) then return false end
  local s = SPELLS[words]
  say(nome and words .. ' "' .. nome or words)
  spellReady[words] = now + s.cd
  if s.gcd ~= 0 then groupReady[s.g], groupStart[s.g] = now + (s.gcd or s.cd), now end
  if s.g == 1 or s.g == 4 then Pala.travaRuna(2000) end
  last = { words = words, g = s.g, t = now }
  return true
end

function Pala.deMolho(words) return (spellReady[words] or 0) > now + 5000 end -- o servidor recusou por level ou reset

-- MEDIDO no Primot (23/12): depois de MW ou SD a proxima runa so sai com 1 s, e antes disso ela some SEM aviso; depois de magia de ataque
-- (a especial tambem) ou paralyze, so com 2 s. Cura e potion nao atrapalham. A folga cobre a variacao do ping
-- e as engasgadas do client: aumenta quando uma runa some sem motivo e diminui devagar enquanto da certo. Cada PC acha a sua
if type(cfg.runaFolga) ~= "number" then cfg.runaFolga = 130 end
function Pala.folgaRuna(saiu) cfg.runaFolga = saiu and math.max(90, cfg.runaFolga - 5) or math.min(220, cfg.runaFolga + 20) end
local runaLivreEm = -1e9
function Pala.runaPronta() return now >= runaLivreEm and Pala.recarga(1) >= 1 end
function Pala.travaRuna(ms) runaLivreEm = math.max(runaLivreEm, now + ms + cfg.runaFolga) end
function Pala.zerarRecargas()
  runaLivreEm, depoisDaRuna = -1e9, -1e9
  spellReady, groupReady, groupStart, refused, last = {}, {}, {}, {}, nil
end

-- o servidor recusou a runa: ela nao gastou a vez, entao a vez volta
function Pala.runaDevolve(ms) runaLivreEm, depoisDaRuna, groupReady[1] = now + ms, now + ms, now + ms end
function Pala.grupoUsou(g, ms) groupReady[g], groupStart[g] = now + ms + (g == 1 and cfg.runaFolga or 0), now if g == 1 then Pala.travaRuna(ms) depoisDaRuna = now + ms + cfg.runaFolga end end
-- runas dividem o cooldown do grupo de ataque
function Pala.useRune(id, target, cd)
  if not Pala.runaPronta() or (Pala.exivaQuer or 0) > now then return false end
  g_game.useInventoryItemWith(id, target, -1)
  Pala.grupoUsou(1, cd)
  return true
end

-- a magia saiu: esquece as recusas antigas
Pala.eco = 150 -- quanto demora entre mandar e o servidor responder (ms): as paredes do cerco precisam disso
onTalk(function(name, _, _, text)
  if name ~= player:getName() then return end
  text = text:lower()
  refused[text] = nil
  if last and last.words == text and not last.eco and now - last.t < 1500 then
    last.eco = true
    Pala.eco = Pala.eco * 0.7 + (now - last.t) * 0.3
  end
end)

-- O servidor recusou a magia: libera a proxima da lista em vez de travar a rotacao.
-- Recusa por falta de level/reset repetida 3x deixa a magia de molho por 1 minuto.
local failureMode = modules.gamelib and modules.gamelib.MessageModes and modules.gamelib.MessageModes.Failure
onTextMessage(function(mode, text)
  if failureMode and mode ~= failureMode then return end
  if not last or now - last.t > 600 then return end
  text = text:lower()
  if text:find("exhaust") or text:find("exaust") then
    spellReady[last.words] = now + 250
    groupReady[last.g] = now + 250
    if last.g == 1 or last.g == 4 then runaLivreEm = now + 250 end
  else
    if SPELLS[last.words].gcd ~= 0 then groupReady[last.g] = now end
    spellReady[last.words] = now + 2000
    if text:find("level") or text:find("reset") or text:find("learn") or text:find("vocation") then
      refused[last.words] = (refused[last.words] or 0) + 1
      if refused[last.words] >= 3 then
        spellReady[last.words] = now + 60000
        refused[last.words] = nil
      end
    end
  end
  last = nil
end)

-- MAGO SO USA EXURA VITA (29/12, pedido do dono): exura e exura gran curam pouco e gastam a mesma recarga, e a vita ficava sem sair na hora do combo.
-- As fracas so abaixo do level da vita (depois de um reset) ou se o servidor recusar a vita
function Pala.curas(forte)
  local v = Pala.voc()
  if v.mago and lvl() >= SPELLS["exura vita"].lvl and not Pala.deMolho("exura vita") then return { "exura vita" } end
  return forte and v.forte or v.leve
end
-- em PvP a cura do aliado so sai com o mago quase cheio: ela gasta a recarga da vita
function Pala.magoPrecisaDaVita(hpp) return Pala.voc().mago == true and Pala.emPvp and hpp < 95 end
-- mana que sempre sobra para uma cura do seu level
function Pala.reserva()
  local l = lvl()
  for _, words in ipairs(Pala.voc().forte) do
    if l >= SPELLS[words].lvl then return SPELLS[words].mana end
  end
  return 20
end

-- a pagina Nave troca estas respostas (nave.lua)
function Pala.daNave() return false end
function Pala.meuChar() return false end
function Pala.huntDeOutroMeu() end
function Pala.quererHunt() end
function Pala.naveMC() return false end
function Pala.naveLiderTemplo() return false end
function Pala.naveSolo() return false end
function Pala.soloBato() return true end
function Pala.redeLer() end -- rede.lua: chars de outro computador
function Pala.redeEscrever() end
function Pala.redeLigada() return false end
function Pala.redeAplicada() return false end
function Pala.redeAplicou() end
function Pala.redeTem() return false end
function Pala.redePlanoTem() return false end
function Pala.socorroTem() return false end
function Pala.socorroPista() end
function Pala.socorroIndo() return false end
function Pala.socorroAjudando() return false end
function Pala.socorroEstado() end
function Pala.socorroOuvir() end
function Pala.socorroPodeGuardar() return true end
function Pala.caladoPeloServidor() return false end -- o servidor calou este char (amigos.lua)
function Pala.colaModo() end -- quem cola no alvo: "todos", "rpek", "ek" ou nil (cerco.lua)
function Pala.colaOuvir() end
function Pala.colaContar() end
function Pala.socorroLideres() return {} end
function Pala.socorroTexto() return "" end
function Pala.redePassei() end
function Pala.redeCombo() end
-- modo task (tasks.lua): nil = desligado, a escolha da hunt fica igual a de sempre
function Pala.taskNota() end
-- cor de escada (210 a 213) ou de teleporte (215) no mapa. A NEVE tambem e 215: teleporte fica sozinho, neve tem vizinhos da mesma cor.
-- Sem isto o gelo inteiro parecia escada: no Frost Dragon ele nao desviava, nao cortava caminho e nao dava o passo de lado
local corVista, corN = {}, 0
function Pala.corEscada(p)
  local c = g_map.getMinimapColor(p)
  if c < 210 or c > 215 then return false end
  if c <= 213 then return true end
  local k = p.x .. "," .. p.y .. "," .. p.z
  local r = corVista[k]
  if r and r.t > now then return r.v end
  local n = 0
  for x = -1, 1 do for y = -1, 1 do if (x ~= 0 or y ~= 0) and g_map.getMinimapColor({ x = p.x + x, y = p.y + y, z = p.z }) == c then n = n + 1 end end end
  corN = corN + 1
  if corN > 4000 then corVista, corN = {}, 0 end
  corVista[k] = { v = n < 2, t = now + 30000 } -- o mapa pode ainda estar sendo descoberto: confere de novo depois
  return n < 2
end
function Pala.taskEspera() return false end
function Pala.huntMatando() return false end
function Pala.huntBarrada() return false end
function Pala.huntVazia() return false end
function Pala.huntMarcarVazia() end
function Pala.bossando() return false end -- fazendo os bosses da Boss Room (boss.lua)
function Pala.bossSala() return false end -- dentro da sala de um boss
function Pala.bossSegura() end
function Pala.bossEstado() end
function Pala.bossLargar() return true end
function Pala.bossParar() end
function Pala.bossAntesDeSair() return false end
function Pala.bossTexto() return "" end
function Pala.morteBicho() end
function Pala.taskPeso() return 0 end
function Pala.taskAtual() end
function Pala.taskCartao() end
function Pala.naveEstados() return {} end -- estado dos outros chars da nave
function Pala.naveLider() end
function Pala.naveVez() return true end
function Pala.revidando() return false end
function Pala.correrAtras() end
function Pala.maoFechada() return false end
function Pala.alvoDoLider() end
function Pala.combando() return false end
function Pala.amigosParty() return false end -- o lider da party e um amigo de outro PC
function Pala.amigosLista() return {} end
function Pala.amigosPk() end
function Pala.deveConta() return false end
function Pala.comprandoStamina() return false end
function Pala.exetaIndo() return false end -- exeta.lua: o Knight indo tirar bicho de cima do mago
function Pala.questAtiva() end -- quest.lua: todas as naves em fila atras do Knight
function Pala.questConfia() return false end
function Pala.questTexto() end
function Pala.questOuvir() end
function Pala.redePorta() end
function Pala.diarioOuvir() end
function Pala.recompensaFalta() end -- recompensa.lua: o aparelho do templo, uma vez por dia
function Pala.recompensaAnda() return false end
function Pala.recompensaSegura() return false end
function Pala.questPlanoFim() end
function Pala.cofreMarcar() end -- cofre.lua: boss coins num char so
function Pala.cofreEstado() end
function Pala.cofreAnda() return false end
function Pala.cofreAcabou() return true end
function Pala.cofreSegura() return false end
function Pala.cofreTexto() end
function Pala.cofreOuvir() end
function Pala.cacaAlvo() end -- player que estou cacando (so quem decide: lider ou char sozinho)
function Pala.cacaAtiva() return false end -- a viagem e da caca, nao da hunt
function Pala.cacaHunt() end
function Pala.cacaEstado() end
function Pala.cacaInfo() end -- nome e situacao da caca, minha ou do meu lider
function Pala.pvpAtivo() end
function Pala.alvoVivo() return true end
function Pala.cacaCorre() return false end -- procurando o player: ninguem para para bater em bicho
function Pala.correrDireto() end
function Pala.cacaChegou() return false end
function Pala.cacaGuardando() return false end -- socorro: esperando o PK voltar, na entrada da hunt atacada
function Pala.socorroViu() end
function Pala.podeSemCaveira() return false end
function Pala.salvandoQuem() end -- companheiro sem mana ou morrendo no PvP (salvar.lua)
function Pala.salvarAnda() return false end
function Pala.temManaPraDar() return true end
function Pala.abriPk() end -- o player em quem EU bati primeiro, na mao
function Pala.cacaNoLocal() end
function Pala.esperandoGold() return false end
-- resposta do servidor ao !bless: "ok", "sem" (falta gold) ou nil (nao e resposta). Olhar um player chamado "Dinheiro" ja foi lido como falta de gold
function Pala.lerBless(t)
  t = tostring(t):lower()
  if t:find("^you see") or t:find("^loot") or t:find("autoloot") or t:find("sem bless") or t:find("blessed shield") then return end -- o escudo no !autoloot ("ja tem blessed shield") contava como bless confirmada
  local function tem(l) for _, x in ipairs(l) do if t:find(x, 1, true) then return true end end return false end
  local nega = tem({ "suficiente", "insuf", "enough", "n't", "not have", "cannot", "nao ", "n\227o ", "precisa", "need", "falta" })
  if nega and tem({ "dinheiro", "money", "gold", "saldo", "coin", "cash" }) then return "sem" end
  if tem({ "bless", "aben", "benc", "ben\231" }) and tem({ "comprou", "bought", "possui", "ja tem", "j\225 tem", "already", "recebeu", "received", "agora tem" }) then return "ok" end
end
function Pala.blessOk() return true end
function Pala.blessEstado() return true end
function Pala.pedirBless() end
function Pala.faltouGold() return false end -- pede aos outros chars; true = esperando
function Pala.doandoGold() return false end
function Pala.cercoQuer() return false end
function Pala.cercoLigado() return false end
function Pala.souAtacante() return true end
function Pala.reforcoAtual() end
function Pala.reforcoSai() return false end
function Pala.recuoSo() return false end
function Pala.souReforco() return false end
function Pala.foraDaBriga() return false end
function Pala.sobroNaBriga() return false end
function Pala.sairDaBriga() end
function Pala.reforcoPista() end
function Pala.alvoMarcado() end
function Pala.alvoFugindo() return false end
function Pala.comboEspera() return false end
function Pala.comboFoi() end
function Pala.temInocente() return true end
function Pala.naveOn() return false end
function Pala.mudarJeito() end
function Pala.goldNave() return Pala.goldSessao() end
function Pala.naveNumero() end -- 1 ou 2 com as duas naves ligadas
function Pala.outraNave() end
function Pala.naveReforco() return false end
function Pala.areaNave() return "fere" end -- "ok", "testar" ou "fere": magia de area com aliado dentro
function Pala.areaPassou() end
function Pala.eRingNoDedo() return false end
function Pala.eRingEmVezDeUtamo() return false end -- mago com o Energy Ring ligado: na briga o anel entra no lugar do utamo
function Pala.naveSaindo() return Pala.voltando() end -- eu ou o lider indo embora da hunt?
function Pala.lvlAliado() end
function Pala.aguenta() return true end -- o aliado aguenta mais uma area minha?
function Pala.naveReunindo() return false end -- lider: falta alguem para sair do templo?
function Pala.naveEsperar() return false end -- lider: alguem da nave ainda esta fora da PZ e em luta?
function Pala.protegido() return false end -- nick na lista de aliados ou de amigos
function Pala.ehAmigo() return false end
function Pala.aliado(c) return c:isPartyMember() or Pala.daNave(c:getName()) or Pala.protegido(c:getName()) end

-- ---------------------------------------------------------------- mapa
function Pala.alvo()
  local t = g_game.getAttackingCreature()
  if t and t:getPosition() and t:getPosition().z == posz() then return t end
end

-- monstros ate range sqm; e se ha algum player de fora da party/amigos na tela
function Pala.arredores(range)
  local mobs, stranger = 0, false
  for _, c in ipairs(getSpectators(false)) do
    if c:isMonster() then
      if getDistanceBetween(pos(), c:getPosition()) <= range and c:getHealthPercent() > 0 then
        mobs = mobs + 1
      end
    elseif c:isPlayer() and not c:isLocalPlayer() and not Pala.aliado(c) then
      stranger = true
    end
  end
  return mobs, stranger
end

function Pala.temBackpackAberta()
  for _ in pairs(getContainers()) do return true end
  return false
end

function Pala.usarItem(id, target) Pala.pocaoEm = now g_game.useInventoryItemWith(id, target or player, -1) end
