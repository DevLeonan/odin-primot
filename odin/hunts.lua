-- HUNTS: todas as hunts da sala de teleportes, com caminho do templo pronto.
-- O ranking usa a medicao feita no jogo e se corrige sozinho enquanto voce caca.
local HUNTS = { -- arquivo da cave, nome, level minimo de partida
  { "rotworm_subsolo_templo", "Rotworm", 8 }, { "cyclops", "Cyclops", 25 }, { "dragon", "Dragon", 30 },
  { "giant_spider", "Giant Spider", 45 }, { "hero_bonebeast", "Hero e Bonebeast", 60 }, { "dragon_lord", "Dragon Lord", 80 },
  { "frost_dragon", "Frost Dragon", 150 }, { "hydra", "Hydra", 170 }, { "spectral", "Spectral", 200 },
  { "lizard", "Lizards", 200 }, { "wyrm_fury", "Wyrm e Fury", 250 }, { "warlock", "Warlock", 250 },
  { "demon_1", "Demon 1", 250 }, { "demon_2", "Demon 2", 250 }, { "behemoth", "Behemoth", 250 },
  { "medusa_serpent", "Medusa e Serpent", 280 }, { "hydra_medusa", "Hydra e Medusa", 300 }, { "grim_reaper", "Grim Reaper", 300 },
  { "ghastly_undead", "Ghastly e Undead", 300 }, { "dark_torturer", "Dark Torturer", 300 }, { "plaguesmith", "Plaguesmith", 300 },
  { "asura", "Asura", 300 }, { "guzzlemaw", "Guzzlemaw", 300 }, { "lost_soul_mean", "Mean Lost Soul", 300 },
  { "blightwalker", "Blightwalker", 350 }, { "cobra", "Cobra", 350 }, { "falcon", "Falcon", 350 },
  { "issavi_lamassu", "Issavi", 350 }, { "inferniarch", "Inferniarch", 350 }, { "hellhound", "Hellhound", 350 },
  { "gazer_spectre", "Gazer Spectre", 400 }, { "bulltaur_brute", "Bulltaur", 400 }, { "vexclaw", "Vexclaw", 400 },
  { "werelion", "Werelion", 400 }, { "weretiger", "Weretiger", 400 }, { "breach_brood", "Breach Brood", 500 },
  { "emerald_tortoise", "Emerald Tortoise", 600 }, { "books_library", "Library", 600 }, { "many_faces", "Many Faces", 700 },
  { "infernal_demon", "Infernal Demon", 700 }, { "rotten_golem", "Rotten Golem", 700 }, { "bony_sea_devil", "Bony Sea Devil", 700 },
  { "darklight", "Darklight", 800 }, { "rotten_maggot", "Rotten Maggot", 800 }, { "devovorga", "Devovorga", 800 }, { "crypt", "Crypt", 800 },
}
local POR = {}
for _, h in ipairs(HUNTS) do POR[h[1]] = h end
if type(cfg.medidas) ~= "table" then cfg.medidas = {} end
if type(cfg.cheias) ~= "table" then cfg.cheias = {} end
if type(cfg.perigo) ~= "table" then cfg.perigo = {} end
if type(cfg.vazias) ~= "table" then cfg.vazias = {} end
-- HUNT VAZIA. Issavi: os bichos ficam escondidos e o caminho nunca chega neles (medida duas vezes, zero mortes). O piloto nao vai mais la.
-- Qualquer outra em que eu fique minutos sem achar bicho sai da lista por um tempo, senao eu voltava ao templo e entrava nela de novo, sem fim
local ESCONDIDA = { issavi_lamassu = true }
function Pala.huntVazia(nome) return nome ~= nil and (tonumber(cfg.vazias[nome]) or 0) > os.time() end
local function semBicho(nome) return Pala.huntVazia(nome) or ESCONDIDA[nome] and (cfg.autoCave or cfg.insistir ~= nome) or false end
function Pala.huntMarcarVazia(nome)
  if not POR[nome] then return end
  local m = cfg.medidas[nome]
  local deu = not ESCONDIDA[nome] and m and m.motivo == "ok" and (m.expH or 0) > 0 -- ja cacei bem nela: deve ser outro grupo limpando. Volta a valer logo
  cfg.vazias[nome] = os.time() + (deu and 3600 or 86400)
  if cfg.insistir == nome then cfg.insistir = nil end
  Pala.arquivo("piloto.txt", nome .. " vazia: nao volto la por " .. (deu and "1 h" or "24 h"))
  Pala.aviso(POR[nome][2] .. " esta vazia: vou para outra hunt.", "perigo")
  saveConfig()
end
if cfg.evitarCheia == nil then cfg.evitarCheia = true end
if cfg.focoHunt ~= "exp" and cfg.focoHunt ~= "gold" and cfg.focoHunt ~= "meio" then cfg.focoHunt = "meio" end
if type(cfg.trocaMin) ~= "number" then cfg.trocaMin = 60 end

if type(cfg.naveOusadia) ~= "number" then cfg.naveOusadia = 60 end
if type(cfg.naveTroca) ~= "number" or not cfg.naveTroca60 then cfg.naveTroca, cfg.naveTroca60 = 60, true end
if cfg.huntVersao ~= 2 then cfg.huntVersao, cfg.cheias, cfg.perigo = 2, {}, {} end -- os bloqueios antigos eram regra de char sozinho

-- Roshamuul (Guzzlemaw): a rampa so sobe andando para o NORTE. O caminho antigo tentava entrar pelo lado e ficava embaixo
do
  local r = cfg.rotas and cfg.rotas.guzzlemaw
  for i, s in ipairs(type(r) == "table" and r or {}) do
    if s.t == "salto" and s.x == 2802 and s.y == 808 and s.z == 7 then
      s.x, s.y, s.dir = 2803, 808, 0
      table.insert(r, i, { t = "ir", x = 2803, y = 811, z = 7 })
      break
    end
    if s.t == "salto" and s.x == 2803 and s.y == 809 and s.z == 7 then s.y = 808 end -- parava uma casa antes da rampa e ficava embaixo
  end
end
for _, m in pairs(cfg.medidas) do if m.motivo == "cavebot parou" and (m.seg or 0) >= 60 and (m.expH or 0) > 0 then m.motivo = "ok" end end

-- gold por hora da hunt toda, medido no jogo. As medidas antigas da nave so contavam o lider: ate medir de novo vale pelo menos isto
local GOLD = { behemoth = 40, werelion = 45, grim_reaper = 40, hydra = 28, demon_2 = 22, demon_1 = 15, bulltaur_brute = 13, vexclaw = 12, lost_soul_mean = 12, hydra_medusa = 10, frost_dragon = 10, dragon_lord = 7 }
if cfg.goldNave ~= 1 then
  cfg.goldNave = 1
  for nome, g in pairs(GOLD) do local m = cfg.medidas[nome] if m and m.motivo == "ok" and not m.tot and (m.goldH or 0) < g * 1e6 then m.goldH = g * 1e6 end end
end
local function atual() return storage._configs.cavebot_configs.selected end
local function curto(n)
  return n >= 1e6 and string.format(n >= 1e8 and "%.0fkk" or "%.1fkk", n / 1e6) or string.format("%.0fk", n / 1e3)
end

-- acabou de carregar (relogou depois de morrer): os MCs levam uns segundos para aparecer. Ate la vale a nave de antes, senao o lider se acha
-- sozinho, escolhe uma hunt fraca e 1 min depois troca de novo ("sai da hunt do nada")
local nasci = now
-- 30/12: no notebook um client as vezes demora mais de 3 s para dar noticia. O lider achava que a nave tinha encolhido, dizia que nao havia task para o
-- level, ia para a hunt de exp, o MC reaparecia e ele voltava para a da task, sem parar. Quem some continua contando por 5 min, a menos que saia da nave
local firme = nil -- { n, menor, druid, t, m = lista da nave }
local function grupoFirme()
  local n, menor, druid = Pala.grupoNave()
  local g = Pala.naveGrupo and Pala.naveGrupo()
  local m = type(g) == "table" and tostring(g.on) .. table.concat(type(g.membros) == "table" and g.membros or {}, ",") or ""
  if firme and firme.m == m and n < firme.n and now - firme.t < 300000 then return firme.n, math.min(menor, firme.menor), druid or firme.druid end
  firme = { n = n, menor = menor, druid = druid, t = now, m = m }
  return n, menor, druid
end
function Pala.grupoTamanho() return Pala.grupoNave and (grupoFirme()) or 1 end
local function grupo()
  if not Pala.grupoNave then return 1, lvl(), false end
  local n, menor, druid = grupoFirme()
  local m = cfg.naveForma
  if Pala.liderNave and Pala.liderNave() == player:getName() then
    if type(m) == "table" and n < m.n and now - nasci < 120000 and os.time() - m.t < 1800 then return m.n, math.min(menor, m.menor), druid or m.druid end
    if n > 1 or now - nasci > 120000 then cfg.naveForma = { n = n, menor = menor, druid = druid, t = os.time() } end
  end
  return n, menor, druid
end
local function quantos() return (grupo()) end
-- reprovada por um grupo menor que o de agora: nao vale mais, merece outra chance
local function eraMenor(tam) return quantos() > (tonumber(tam) or 2) end
-- PERIGO TEM VALIDADE (30/12). No notebook 17 hunts estavam proibidas "ate o level 460 a 541" por mortes de quando a nave tinha 516; ela caiu para 430 e nada
-- mais servia, nem Dragon e Cyclops. Agora vale 24 h, como a hunt que matou a nave toda, e nao vale para hunt com menos da metade do meu level
if type(cfg.perigo) == "table" and not cfg.perigoV2 then
  cfg.perigoV2 = true
  for _, p in pairs(cfg.perigo) do if type(p) == "table" and not p.t then p.t = os.time() - 64800 end end -- as antigas, sem data: mais 6 h
end
local function perigoDe(nome)
  local p = cfg.perigo[nome]
  if type(p) ~= "table" then return end
  if os.time() - (tonumber(p.t) or 0) > 86400 then cfg.perigo[nome] = nil return end
  if p.n < 5 and POR[nome] and POR[nome][3] * 2 <= lvl() then return end
  return p
end
-- level em que a hunt fica segura: o da tabela, corrigido pelo tanto de vida que ela tirou na medicao
function Pala.levelDaHunt(nome)
  local h, m = POR[nome], cfg.medidas[nome]
  if not h then return end
  local min = h[3]
  if m and (m.motivo == "MORREU" or m.motivo == "forte demais") then min = math.max(min, m.lvl + 50)
  elseif m and m.hpMin and m.lvl then min = math.max(min, math.min(m.lvl, min * 1.6, m.lvl * (100 - m.hpMin) / 75)) end
  local p = perigoDe(nome)
  if p and p.n >= 2 and not eraMenor(p.tam) then min = math.max(min, p.lvl + 25) end
  return math.floor(min)
end

-- nave: varios chars batendo e um druid curando aguentam hunts acima do level de um char sozinho.
-- vale o char de menor level: devolve o level dele e o quanto o minimo da hunt cai
-- morrendo para bicho em sequencia, a conta esta otimista demais: sem parar, desce para hunts mais faceis na ultima hora.
-- 2 mortes: perde o desconto da nave. 4: vale como se tivesse 70% do level. 6 ou mais: metade
local function mortesDeBicho()
  local n, ult = 0, 0
  for _, t in ipairs(type(cfg.mortesBicho) == "table" and cfg.mortesBicho or {}) do
    if os.time() - t < 3600 and t - ult >= 20 then n, ult = n + 1, t end -- a nave toda caindo junto conta uma vez
  end
  return n
end
local function freio()
  local n = mortesDeBicho()
  return n >= 6 and 0.5 or n >= 4 and 0.7 or 1, n >= 2
end
local function forca()
  local n, menor, druid = grupo()
  if n < 2 then return lvl(), 1 end
  return math.min(lvl(), menor), 1 / (1 + cfg.naveOusadia / 100 * (druid and 1 or 0.6) * (n == 2 and 0.5 or n >= 4 and 1.2 or 1)) -- 2 chars aguentam menos, 4 aguentam mais
end
-- NAVE TODA: 2 ou mais chars mortos por bicho na mesma hunt em menos de 2 min. Uma hora de castigo nao ensinava nada: ela voltava no mesmo level
-- e morria de novo. Agora so volta com 20 levels a mais, ou depois de 24 h
local SUBIR = 20
local function barrada(nome)
  local b = type(cfg.naveCaiu) == "table" and cfg.naveCaiu[nome]
  if type(b) ~= "table" then return false end
  if lvl() >= b.lvl + SUBIR or os.time() - b.t > 86400 or lvl() < b.lvl * 0.4 then cfg.naveCaiu[nome] = nil return false end
  return true
end
Pala.huntBarrada = barrada
-- NAO QUERO ESTA HUNT SOZINHO (29/12): o modo task pos o Knight sozinho na falcon por uma task de 30 horas, com pouca exp. Vale ate voce escolher a hunt
-- na mao de novo. Com a nave junto (2 chars ou mais) ela continua valendo
if type(cfg.huntNao) ~= "table" then cfg.huntNao = {} end
local function recusada(nome) return cfg.huntNao[nome] == true and cfg.insistir ~= nome and quantos() < 2 end
local function fora(nome) return barrada(nome) or recusada(nome) end
function Pala.huntRecusar(nome)
  nome = nome or atual()
  if not POR[nome] then return Pala.aviso("Escolha uma hunt primeiro.") end
  if Pala.naveMC() then return Pala.aviso("Este char segue o lider. Faca isso no lider.") end
  cfg.huntNao[nome] = true
  if cfg.insistir == nome then cfg.insistir = nil end
  if not cfg.autoCave then cfg.autoCave = true Pala.refresh("autoCave") end -- sem o piloto ele ficaria parado nela
  Pala.huntEsquecer()
  Pala.escolherDeNovo()
  Pala.arquivo("piloto.txt", "voce nao quer " .. nome .. " sozinho")
  Pala.aviso("Sozinho nao caco mais em " .. POR[nome][2] .. ". Vou para outra hunt.", "ok")
  saveConfig()
end
function Pala.huntBarrar(nome, quantos)
  if not POR[nome] then return end
  if type(cfg.naveCaiu) ~= "table" then cfg.naveCaiu = {} end
  cfg.naveCaiu[nome] = { lvl = lvl(), t = os.time() }
  cfg.insistir = cfg.insistir ~= nome and cfg.insistir or nil
  Pala.arquivo("piloto.txt", nome .. " matou " .. quantos .. " da nave: so volto la no level " .. lvl() + SUBIR .. " ou amanha")
  Pala.aviso(POR[nome][2] .. " matou a nave toda: so volto la com " .. SUBIR .. " levels a mais.", "perigo")
  saveConfig()
end
local function falhou(m) return m ~= nil and (m.motivo == "forte demais" or m.motivo == "MORREU") end
function Pala.podeHunt(nome)
  if fora(nome) or semBicho(nome) then return false end
  local nivel, f = forca()
  local m, p = cfg.medidas[nome], perigoDe(nome)
  if p and not eraMenor(p.tam) and (p.n >= 2 or f < 1 and POR[nome][3] > nivel) and lvl() < p.lvl + 25 then return false end -- o desconto da nave nao vale para onde ela mesma ja morreu
  if falhou(m) and m.nave and not eraMenor(m.tam) then return f < 1 and lvl() >= m.lvl + 40 or f == 1 and nivel >= POR[nome][3] * 1.6 end -- a nave nao aguentou: so 40 levels acima
  local r, semDesconto = freio()
  if p and p.n >= 5 and not eraMenor(p.tam) then semDesconto = true end -- matou muito a nave: so volta com o level cheio da hunt, sem o desconto de grupo
  return nivel * r >= math.floor(Pala.levelDaHunt(nome) * (semDesconto and 1 or f))
end

-- exp/h esperada no level de agora (o rate do servidor cai conforme o level sobe)
function Pala.notaHunt(nome)
  local m = cfg.medidas[nome]
  if not m or not m.expH or m.motivo ~= "ok" then return 0 end
  return m.expH / Pala.rateExp(m.lvl) * Pala.rateExp(lvl()) * math.min(1.5, lvl() / m.lvl) -- o dano cresce com o level
end
local function deixar(nome, pk)
  local nave = Pala.grupoNave and Pala.grupoNave() > 1
  cfg.cheias[nome] = os.time() + (nave and not pk and cfg.naveTroca or cfg.trocaMin) * 60 -- com PK na hunt espera o tempo cheio
  cfg.huntDeixada = nome
end
-- PK matou um char seu: todos os seus chars evitam a hunt pelo mesmo tempo, mesmo quem nao estava la
local ARQ_PK = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/pk.json"
local pkLido, pkQuando = {}, -10000
local function pkHunts()
  if now - pkQuando < 3000 then return pkLido end
  pkQuando = now
  local ok, t = pcall(function() return g_resources.fileExists(ARQ_PK) and json.decode(g_resources.readFileContents(ARQ_PK)) end)
  pkLido = ok and type(t) == "table" and t or {}
  return pkLido
end
local function avisarPk(nome)
  pkQuando = -10000
  local t = pkHunts()
  t[nome] = math.max(tonumber(t[nome]) or 0, cfg.cheias[nome])
  pcall(function() g_resources.writeFileContents(ARQ_PK, json.encode(t)) end)
end
-- PK matou um dos nossos nesta hunt ha pouco. So volta antes da hora se VOCE escolher ela de novo na lista
function Pala.huntComPk(nome) return nome ~= nil and cfg.insistir ~= nome and (tonumber(pkHunts()[nome]) or 0) > os.time() end
-- em que hunt eu estou agora, pelo lugar (vale tambem com o CaveBot desligado e voce jogando na mao)
function Pala.huntAqui(onde)
  local p, melhor, md = onde or pos(), nil, nil
  for nome, r in pairs(cfg.rotas) do
    local u = POR[nome] and type(r) == "table" and r[#r]
    if u then
      local x, y, z = u.nx or u.x, u.ny or u.y, u.nz or u.z
      local d = math.max(math.abs(x - p.x), math.abs(y - p.y))
      if z == p.z and d <= 150 and (not md or d < md) then melhor, md = nome, d end
    end
  end
  return melhor
end
-- a briga pode ser em outro andar da mesma hunt: 29/12 10:57 o Druid apanhou 2 min em 446,486,10, a entrada da werelion e 449,484,9, e ninguem soube onde ir
function Pala.huntPerto(onde)
  local certa = Pala.huntAqui(onde)
  if certa then return certa end
  local p, melhor, md = onde or pos(), nil, nil
  for nome, r in pairs(cfg.rotas) do
    local u = POR[nome] and type(r) == "table" and r[#r]
    if u then
      local x, y, z = u.nx or u.x, u.ny or u.y, u.nz or u.z
      local d, a = math.max(math.abs(x - p.x), math.abs(y - p.y)), math.abs(z - p.z)
      if a <= 3 and d <= 100 and (not md or d + a * 10 < md) then melhor, md = nome, d + a * 10 end
    end
  end
  return melhor
end
local function livre(nome)
  return not semBicho(nome) and math.max(cfg.cheias[nome] or 0, tonumber(pkHunts()[nome]) or 0) < os.time() and not Pala.huntDeOutroMeu(nome) -- outro char seu ja esta la
end

-- a hunt que este grupo mais quer, e quanto ele perde por hora (gold ou exp, conforme o foco) se ficar com a segunda.
-- Os outros chars seus leem isto: a hunt boa fica com quem perderia mais, e nao com quem chegou primeiro
local quero, queroEm = nil, -1e9
local carregouEm = now
function Pala.quererHunt()
  -- testando outra hunt o piloto desliga o autoCave por uns minutos: a hunt boa continua sendo deste grupo
  local testando = type(cfg.medir) == "table" and cfg.medir.ativo and cfg.medir.autoCave
  if not cfg.autoCave and not testando or Pala.naveMC() then return end
  if now - queroEm < 15000 then return quero and quero.nome, quero and quero.perda end
  queroEm = now
  local a, b
  local tk, tkNota = nil, 0
  local campo = cfg.focoHunt == "exp" and "nota" or "gold"
  for _, h in ipairs(HUNTS) do
    local nome = h[1]
    if cfg.rotas[nome] and Pala.podeHunt(nome) and math.max(cfg.cheias[nome] or 0, tonumber(pkHunts()[nome]) or 0) < os.time() then
      local nota = Pala.notaHunt(nome)
      local x = nota > 0 and { nome = nome, nota = nota, gold = cfg.medidas[nome].goldH or 0 } or nil
      if x and (not a or x[campo] > a[campo]) then a, b = x, a elseif x and (not b or x[campo] > b[campo]) then b = x end
      local t = Pala.taskNota(nome)
      if t and t > tkNota then tk, tkNota = nome, t end
    end
  end
  local n = 1
  for _ in ipairs(Pala.naveEstados()) do n = n + 0.6 end -- na nave cada um pega um pouco menos que o lider
  -- acabou de recarregar: os MCs ainda nao apareceram. Vale o tamanho que a nave tinha, senao a hunt boa vai para outro char por engano
  if now - carregouEm < 90000 then n = math.max(n, tonumber(cfg.naveTam) or 1) else cfg.naveTam = n end
  if a and cfg.medidas[a.nome].tot then n = 1 end -- ja e o gold da nave toda
  if tk and a then quero = { nome = tk, perda = a[campo] * Pala.taskPeso() * n } return quero.nome, quero.perda end
  quero = a and { nome = a.nome, perda = (a[campo] - (b and b[campo] or 0)) * n } or nil
  return quero and quero.nome, quero and quero.perda
end

function Pala.rankingHunts()
  local l = {}
  for _, h in ipairs(HUNTS) do
    if cfg.rotas[h[1]] and Pala.podeHunt(h[1]) then table.insert(l, { nome = h[1], titulo = h[2], nota = Pala.notaHunt(h[1]), min = h[3], cheia = not livre(h[1]) }) end
  end
  local maxE, maxG = 1, 1
  for _, h in ipairs(l) do
    h.gold = h.nota > 0 and cfg.medidas[h.nome].goldH or 0
    maxE, maxG = math.max(maxE, h.nota), math.max(maxG, h.gold)
  end
  local pe, pg = 1, 1 -- o foco que voce escolheu: exp, gold ou metade de cada
  if cfg.focoHunt == "exp" then pg = 0.05 elseif cfg.focoHunt == "gold" then pe = 0.05 end
  for _, h in ipairs(l) do
    h.pontos = h.nota / maxE * pe + h.gold / maxG * pg
    local t = Pala.taskNota(h.nome) -- modo task ligado: manda a hunt que fecha task mais rapido
    if t then h.task, h.pontos = t, t * 2 + h.pontos * 0.01 end
  end
  -- SO SOBROU TASK LONGA: vai na que mais rende ENTRE AS QUE TEM TASK. 29/12 13:10: o Druid, com o modo task ligado, foi para a werelion, onde nao tinha
  -- mais nenhuma. So fica sem task quando as que tem dao menos da metade da exp da melhor (o Knight sozinho na guzzlemaw: 26kk contra 150kk)
  if Pala.taskLonga and Pala.taskLonga() then
    local topo = 0
    for _, h in ipairs(l) do if not h.cheia then topo = math.max(topo, h.nota) end end
    for _, h in ipairs(l) do if Pala.taskTem(h.nome) and h.nota >= topo / 2 then h.temTask, h.pontos = true, h.pontos + 10 end end
  end
  table.sort(l, function(a, b) if a.pontos ~= b.pontos then return a.pontos > b.pontos end return a.min > b.min end)
  return l
end

-- ---------------------------------------------------------------- hunts que faltam testar
-- Sem medicao a nota e zero e o piloto nunca iria nela. Entram: as que o level ja permite e nunca foram medidas, as que eram
-- fortes demais 50 levels atras e as que deram errado por outro motivo (PK, caminho), depois de 3 h e no maximo 3 vezes
if type(cfg.testeEm) ~= "number" then cfg.testeEm = 0 end
if cfg.testarHunts == nil then cfg.testarHunts = true end
function Pala.huntsParaTestar()
  local l, topo, topoGold = {}, 0, 0
  for _, h in ipairs(HUNTS) do if cfg.rotas[h[1]] and Pala.podeHunt(h[1]) then topo = math.max(topo, Pala.notaHunt(h[1])) if Pala.notaHunt(h[1]) > 0 then topoGold = math.max(topoGold, cfg.medidas[h[1]].goldH or 0) end end end
  -- matou em menos de 15 s: nao e questao de quantos sao. So com 40 levels a mais, e as mais fortes que ela tambem esperam
  local function relampago(m) return falhou(m) and (m.seg or 0) < 15 and lvl() < (m.lvl or 0) + 40 end
  local function dura(min) -- 2 hunts deste nivel ou mais faceis ja foram demais para mim agora ha pouco: nem adianta tentar esta
    local n = 0
    for _, h in ipairs(HUNTS) do local m = cfg.medidas[h[1]] if h[3] >= 500 and h[3] <= min and relampago(m) then return true end end
    for _, h in ipairs(HUNTS) do local m = cfg.medidas[h[1]] if h[3] <= min and h[3] >= 350 and falhou(m) and not eraMenor(m.tam or not m.nave and 1) and lvl() < m.lvl + 25 then n = n + 1 end end
    return n >= 2
  end
  for _, h in ipairs(HUNTS) do
    local nome, m = h[1], cfg.medidas[h[1]]
    if cfg.rotas[nome] and Pala.podeHunt(nome) and livre(nome) and not (not m and h[3] >= 500 and dura(h[3])) then
      local serve, nota = false, 0
      if relampago(m) then serve = false
      elseif not m then serve, nota = true, 1e9 - h[3] * 1e5 -- nunca pisou: da mais facil para a mais dificil
      elseif (m.falhouEm or 0) > os.time() - 10800 or m.motivo == "ok" and (m.falhas or 0) >= 3 and lvl() < (m.lvl or 0) * 1.5 then serve = false -- deu errado ha menos de 3 h: nao insiste
      elseif m.motivo == "forte demais" or m.motivo == "MORREU" then serve, nota = true, (m.seg or 0) >= 5 and m.expH or 0
      elseif m.motivo ~= "ok" then serve, nota = os.time() - (m.quando or 0) > 10800 and (m.falhas or 0) < (m.motivo == "sem monstro" and 2 or 3), 0
      elseif lvl() > m.lvl * 1.25 or m.lvl > lvl() * 1.35 then -- medida em level bem diferente do meu: a conta e um chute. Se parece das melhores, confere
        local n = Pala.notaHunt(nome)
        serve, nota = n > 0 and n >= topo * 0.8, 5e8 + n
        if cfg.focoHunt == "gold" and (m.goldH or 0) < topoGold * 0.8 then serve = false end -- juntando gold: so vale conferir a que pode render mais
      end
      if serve then table.insert(l, { nome = nome, titulo = h[2], nota = nota, min = h[3], logo = nota >= 5e8 }) end
    end
  end
  table.sort(l, function(a, b) if a.nota ~= b.nota then return a.nota > b.nota end return a.min > b.min end)
  return l
end
function Pala.testarHunts(quantas)
  if Pala.medindo() then return Pala.medirParar("parado por voce") end
  if Pala.naveMC() then return Pala.aviso("Quem testa e o lider da nave.") end
  local l = {}
  for i, h in ipairs(Pala.huntsParaTestar()) do if not quantas or i <= quantas then table.insert(l, h.nome) end end
  if #l == 0 then return Pala.aviso("Nenhuma hunt nova para testar no seu level.") end
  cfg.testeEm = os.time()
  Pala.arquivo("piloto.txt", "testando hunts: " .. table.concat(l, ", "))
  Pala.aviso("Testando " .. #l .. " hunt" .. (#l > 1 and "s" or "") .. ", 4 min em cada. Depois fico na melhor.", "ok")
  Pala.medir(l, 4, 4)
end

-- o que um char seu mediu serve para os outros que ainda nao mediram (arquivo nave/medidas.json)
local ARQ_MED = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/medidas.json"
local function lerMedidas()
  local ok, t = pcall(function() return g_resources.fileExists(ARQ_MED) and json.decode(g_resources.readFileContents(ARQ_MED)) end)
  return ok and type(t) == "table" and t or {}
end
function Pala.compartilharMedida(nome)
  local m = cfg.medidas[nome]
  if not m or m.motivo ~= "ok" and not falhou(m) then return end
  local t = lerMedidas()
  if falhou(m) and t[nome] and t[nome].motivo == "ok" then return end
  t[nome] = { motivo = m.motivo, nave = m.nave, tam = m.tam, lvl = m.lvl, seg = m.seg, expH = m.expH, goldH = m.goldH, tot = m.tot, killsH = m.killsH, hpMin = m.hpMin, quando = m.quando, de = player:getName() }
  pcall(function() g_resources.writeFileContents(ARQ_MED, json.encode(t)) end)
end
macro(30000, function()
  if Pala.medindo() then return end
  for nome, m in pairs(lerMedidas()) do
    local meu = cfg.medidas[nome]
    if type(m) == "table" and m.lvl and m.de ~= player:getName() and POR[nome] and (not meu or meu.motivo ~= "ok" and not meu.nave and (m.quando or 0) > (meu.quando or 0)) then
      cfg.medidas[nome] = m
      Pala.arquivo("piloto.txt", "medicao de " .. nome .. " recebida de " .. tostring(m.de) .. ": " .. (m.motivo == "ok" and math.floor((m.expH or 0) / 1e6) .. "kk/h" or m.motivo .. " no level " .. m.lvl))
    end
  end
end)

-- FICA NA HUNT. So troca em dois casos: mataram um dos nossos nela, ou o level liberou uma hunt melhor que antes nao dava.
-- huntNivel: o maior level em que a hunt ja foi escolhida. huntLivre: voce mexeu no foco ou no automatico, ou acabou um teste: escolhe de novo
if not cfg.huntFicaV1 then cfg.huntFicaV1, cfg.evitarCheia = true, false end
if not cfg.huntDesde then cfg.huntDesde = os.time() end -- primeira carga: sem isto a regra dos 30 min achava que eu estava aqui ha anos
function Pala.escolherDeNovo() cfg.huntLivre = os.time() end
function Pala.huntNova(nome) -- o level que ela pede eu ainda nao tinha
  local nivel, f = forca()
  if type(cfg.huntNivel) ~= "number" or lvl() < cfg.huntNivel * 0.6 then cfg.huntNivel = nivel end -- primeira vez, ou resetou
  return math.floor(Pala.levelDaHunt(nome) * f) > cfg.huntNivel
end
local function anteriorDe(a) -- a hunt de onde sai por vontade propria ha menos de 1 h
  local h = cfg.huntAntes
  return type(h) == "table" and h.para == a and os.time() - (tonumber(h.t) or 0) < 3600 and h.nome or nil
end
function Pala.huntSaiu(de, para) cfg.huntAntes = { nome = de, para = para, t = os.time() } end
function Pala.huntEscolhida() cfg.huntDesde = os.time() cfg.huntLivre, cfg.huntNivel = nil, math.max(tonumber(cfg.huntNivel) or 0, (forca())) end
local guardada, quando = nil, 0
function Pala.huntEsquecer() guardada = nil end
-- tudo que eu queria esta bloqueado: a mais forte que ainda e facil para mim, nunca a que acabou de me matar
-- 30/12, notebook: sem nenhuma hunt aprovada, a reserva era sempre "a melhor que NAO e a de agora": behemoth, hydra, behemoth, hydra... uma troca a cada 35 s.
-- A de agora entra na conta: se ela e a melhor reserva, fica nela
function Pala.huntReserva(a)
  local m, topo = nil, nil
  local ult = type(cfg.huntReservaEm) == "table" and cfg.huntReservaEm or nil
  if ult and ult.nome == a and os.time() - (tonumber(ult.t) or 0) < 2700 and livre(a) and not fora(a) and not semBicho(a) then return a end -- escolhida ha pouco: 45 min nela
  for _, h in ipairs(HUNTS) do
    local nome, min = h[1], h[3]
    if (nome ~= a or livre(a) and not Pala.huntMatando(a)) and cfg.rotas[nome] and not semBicho(nome) and not Pala.huntDeOutroMeu(nome) then
      local nota = fora(nome) and 5e4 - min or livre(nome) and (min <= lvl() * (freio()) * 0.7 and 1e6 + min or 5e5 - min) or 1e5 - min
      if not topo or nota > topo then m, topo = nome, nota end
    end
  end
  if m then cfg.huntReservaEm = { nome = m, t = os.time() } end
  return m
end
-- por que cada hunt esta fora da lista (diario.lua): R sem rota, F barrada, V vazia, P matou a nave ha pouco, M medida como forte demais, N level
function Pala.huntPorque()
  local nivel, f = forca()
  local r, sem = freio()
  local n, l, ok = {}, {}, 0
  for _, h in ipairs(HUNTS) do
    local nome = h[1]
    local m, p = cfg.medidas[nome], perigoDe(nome)
    if Pala.podeHunt(nome) and cfg.rotas[nome] then ok = ok + 1 else
      local q = not cfg.rotas[nome] and "R" or fora(nome) and "F" or semBicho(nome) and "V" or p and not eraMenor(p.tam) and p.n >= 2 and lvl() < p.lvl + 25 and "P" or falhou(m) and m.nave and not eraMenor(m.tam) and "M" or "N"
      n[q] = (n[q] or 0) + 1
      if h[3] <= 300 and #l < 9 then l[#l + 1] = nome:sub(1, 9) .. q .. (q == "N" and Pala.levelDaHunt(nome) or q == "P" and p.lvl or "") end
    end
  end
  local s = "nivel " .. math.floor(nivel) .. " f" .. math.floor(f * 100) .. " freio" .. r .. " mortes" .. mortesDeBicho() .. " ok" .. ok
  for k, v in pairs(n) do s = s .. " " .. k .. v end
  return s .. "; " .. table.concat(l, " ")
end
-- hunt fixada por voce tambem nao vira armadilha: 3 mortes para bicho na ultima hora e ela sai
function Pala.huntMatando(nome) return nome ~= nil and cfg.insistir ~= nome and (cfg.cheias[nome] or 0) > os.time() and mortesDeBicho() >= 3 end
function Pala.melhorCave()
  local a = atual()
  if not POR[a] then return a end -- cave sua: nao mexe
  -- VOCE ESCOLHEU NA MAO e ligou o modo task: a sua escolha vale por 2 h, ate acabar a task de la ou ate morrer nela. Antes o piloto trocava em 13 s
  if cfg.insistir == a and cfg.modoTask and os.time() - (tonumber(cfg.insistirEm) or 0) < 7200 and not Pala.huntVazia(a) then
    local n = Pala.taskPendentes and Pala.taskPendentes(a)
    if n and n > 0 then cfg.insistirTask = true end
    if not (cfg.insistirTask and n == 0) then return a end
    cfg.insistir, cfg.insistirTask = nil, nil
  end
  if Pala.taskEspera() and livre(a) and not fora(a) and lvl() >= POR[a][3] * 0.6 then return a end -- morri nela: nao espera a lista das tasks, senao volta para morrer de novo
  -- MISSAO DIARIA (diaria.lua): enquanto algum char da nave tiver missao aberta, e la que se caca. Morreu para PK nela: fora por 20 min, em vez de 1 h; se quem matou esta na lista de 1 hora, espera ele sair da lista
  local d = Pala.diariaHunt and Pala.diariaHunt()
  if d and Pala.podeHunt(d) and not Pala.huntDeOutroMeu(d) and math.max(cfg.cheias[d] or 0, tonumber(pkHunts()[d]) or 0) - os.time() < 2400 and not (Pala.limiteNaHunt and Pala.limiteNaHunt(d)) then return d end
  Pala.huntNova(a) -- guarda o level de agora: e ele que diz, la na frente, quais hunts sao novas
  if guardada and now - quando < 5000 and guardada.de == a then return guardada.para end
  local melhor, notaAtual = nil, nil
  for _, h in ipairs(Pala.rankingHunts()) do
    if h.nome == a and not h.cheia then notaAtual = h.pontos end
    if not h.cheia and not melhor then melhor = h end
  end
  -- a vida baixou muito nela e a conta passou a pedir mais level, mas ninguem morreu: continua. So morte (cheias, perigo) ou reset tiram
  if not notaAtual and livre(a) and not fora(a) and not perigoDe(a) and lvl() >= (tonumber(cfg.huntNivel) or 0) * 0.8 and lvl() >= POR[a][3] * 0.6 then notaAtual = melhor and melhor.pontos or 1 end
  local para = a
  -- a hunt de onde saiu por morte ou por estar cheia: liberou e e a melhor, volta mesmo com vantagem pequena
  local voltar = melhor and cfg.huntDeixada == melhor.nome and melhor.nome ~= a
  -- a de agora foi medida no meu level e a outra so em level bem mais alto: a conta e um chute, entao precisa compensar muito
  local ma, mn = cfg.medidas[a], melhor and cfg.medidas[melhor.nome]
  local chute = ma and mn and ma.lvl and mn.lvl and lvl() - ma.lvl <= 60 and mn.lvl > lvl() * 1.5
  if melhor and (not notaAtual or voltar or melhor.pontos > notaAtual * (melhor.task and 1.3 or chute and 1.6 or quantos() > 1 and 1.25 or 1.1)) then para = melhor.nome end
  -- modo task: tambem FICA. So muda quando acaba uma task aqui (tasks.lua chama escolherDeNovo) ou quando nao ha mais nenhuma
  local taskAqui = false
  if melhor and melhor.task then
    local aqui = 0
    for _, h in ipairs(Pala.rankingHunts()) do if h.nome == a and h.task and h.task > 0 then taskAqui, aqui = true, h.task end end
    -- outra hunt fecha task 3 vezes mais rapido: vai, em vez de ficar dias numa task de 50 mil com outra de 30 min esperando
    if taskAqui and melhor.nome ~= a and melhor.task >= aqui * 3 and os.time() - (tonumber(cfg.huntDesde) or 0) >= 600 then taskAqui = false end
    if os.time() - (tonumber(cfg.huntDesde) or 0) < 600 and not (Pala.taskPendentes and Pala.taskPendentes(a) == 0) then taskAqui = true end -- sem nada para fazer aqui: vai embora na hora
  end
  if notaAtual and os.time() - (tonumber(cfg.huntLivre) or 0) > 300 and (taskAqui or not (melhor and melhor.task)) then
    para = a
    for _, h in ipairs(Pala.rankingHunts()) do
      if h.pontos <= notaAtual * (quantos() > 1 and 1.25 or 1.1) then break end
      if not h.cheia and Pala.huntNova(h.nome) then para = h.nome break end
    end
  end
  if para == a and (not livre(a) or not notaAtual and not Pala.podeHunt(a)) then para = Pala.huntReserva(a) or a end
  -- NAO FICA NO VAI E VOLTA: cheguei ha menos de 15 min, ou a escolhida e justamente a de onde acabei de vir. So troca se aqui nao da mais (PK, cheia,
  -- level) ou se aqui nao ha mais task nenhuma e la tem
  if para ~= a and notaAtual and livre(a) and not fora(a) then
    local desde = os.time() - (tonumber(cfg.huntDesde) or 0)
    local semTask = cfg.modoTask and Pala.taskPendentes and Pala.taskPendentes(a) == 0 and Pala.taskTem and Pala.taskTem(para)
    if not semTask and (anteriorDe(a) == para and desde < 3600 or anteriorDe(a) ~= nil and desde < 900) then para = a end
  end
  guardada, quando = { de = a, para = para }, now
  return para
end

function Pala.nomeDaHunt(nome) return POR[nome] and POR[nome][2] or tostring(nome) end
function Pala.irParaHunt(nome)
  if not cfg.rotas[nome] then return Pala.aviso("Essa hunt nao tem caminho gravado.") end
  cfg.vazias[nome], cfg.huntNao[nome] = nil, nil -- voce mandou: tento de novo
  if not Pala.podeHunt(nome) then Pala.aviso("Cuidado: recomendado level " .. Pala.levelDaHunt(nome) .. "+.", "perigo") end
  if cfg.autoCave then
    cfg.autoCave = false
    Pala.refresh("autoCave")
    Pala.aviso("Piloto desligado: voce escolheu a hunt.")
  end
  cfg.insistir, cfg.insistirEm, cfg.insistirTask = nome, os.time(), nil
  CaveBot.setCurrentProfile(nome)
  CaveBot.setOff()
  if isInPz() and Pala.noTemplo() then Pala.iniciarIda("hunt escolhida", true) else Pala.voltarTemplo("ir para " .. POR[nome][2], "cave") end
end

-- trocou a hunt na lista do CaveBot: a sua escolha vale, o piloto nao desfaz
local vista, irAoLigar, pronto = nil, false, false
macro(300, function()
  if not pronto then -- o CaveBot carrega depois deste arquivo
    if not CaveBot or not CaveBot.setCurrentProfile then return end
    pronto, vista, Pala.caveMinha = true, atual(), atual()
    local trocarPerfil = CaveBot.setCurrentProfile
    CaveBot.setCurrentProfile = function(nome, ...)
      Pala.caveMinha = nome -- foi o bot
      return trocarPerfil(nome, ...)
    end
  end
  local a = atual()
  if a ~= vista then
    vista = a
    if a ~= Pala.caveMinha and not Pala.medindo() and not Pala.explorando() and not Pala.bossando() then
      Pala.caveMinha, cfg.insistir, cfg.insistirEm, cfg.insistirTask = a, a, os.time(), nil
      if a then cfg.vazias[a], cfg.huntNao[a] = nil, nil end
      if cfg.autoCave then cfg.autoCave = false Pala.refresh("autoCave") end
      Pala.arquivo("piloto.txt", "voce escolheu a hunt " .. tostring(a))
      Pala.aviso("Hunt fixada: " .. (POR[a] and POR[a][2] or tostring(a)) .. ". Para o automatico, ligue Melhor hunt sozinho.", "ok")
      irAoLigar = cfg.rotas[a] ~= nil and cfg.afk
      if irAoLigar and Pala.cacando() and not Pala.voltando() then
        irAoLigar = false
        Pala.cancelarIda()
        CaveBot.setOff()
        if Pala.noTemplo() then Pala.iniciarIda("hunt escolhida", true) else Pala.voltarTemplo("ir para a hunt que voce escolheu", "cave") end
      end
    end
  end
  if irAoLigar and CaveBot.isOn() then
    irAoLigar = false
    if not Pala.noTemplo() then Pala.voltarTemplo("ir para a hunt que voce escolheu", "cave") end
  end
end)

-- ---------------------------------------------------------------- painel
Pala.usarAba("Cave")
Pala.titulo("Melhores hunts", true)
local info = Pala.texto("")
local botoes = {}
for i = 1, 8 do
  botoes[i] = Pala.botao("--", function() if botoes[i].hunt then Pala.irParaHunt(botoes[i].hunt) end end)
end
local bTeste = Pala.botao("TESTAR HUNTS NOVAS", function() Pala.testarHunts() end)
bTeste:setTooltip("Vai em cada hunt que o seu level ja permite e ainda nao tem medicao boa, caca 4 minutos e anota a exp/h. Com 40% de vida ele foge. Clique de novo para parar")
Pala.switch("testarHunts", "Testar conforme o level", "Com Melhor hunt sozinho ligado: liberou hunt nova no seu level, ele testa 4 min e, se render mais, passa a cacar nela")
macro(2000, function()
  local n = #Pala.huntsParaTestar()
  local t = Pala.medindo() and "PARAR O TESTE (" .. math.max(0, #cfg.medir.lista - cfg.medir.i + 1) .. " faltam)" or n > 0 and "TESTAR HUNTS NOVAS (" .. n .. ")" or "Todas testadas"
  if bTeste:getText() ~= t then bTeste:setText(t) end
end)
-- foco: tres botoes, um aceso. Vale na hora: o piloto troca de hunt se outra render mais no foco novo
do
  local ui = setupUI([[
Panel
  height: 25
  margin-top: 2
  layout:
    type: grid
    cell-size: 57 22
    cell-spacing: 2
    num-columns: 3
]])
  local bs = {}
  for _, x in ipairs({ { "exp", "EXP", "So a hunt com mais exp por hora" }, { "gold", "GOLD", "So a hunt com mais gold por hora" }, { "meio", "MEIO", "Meio a meio: metade exp, metade gold" } }) do
    local b = setupUI([[
UIWidget
  font: verdana-11px-antialised
  text-align: center
  border-width: 1
  border-color: #3a3a42
  background-color: #17171b
]], ui)
    b:setText(x[2])
    b:setTooltip(x[3])
    b.onClick = function() Pala.mudarFoco(x[1]) end
    bs[x[1]] = b
    Pala.pintar(b, x[1] == cfg.focoHunt)
  end
  Pala.pecasUI["c:focoHunt"] = ui
  function Pala.mudarFoco(f)
    cfg.focoHunt, guardada = f, nil
    Pala.escolherDeNovo()
    for k, w in pairs(bs) do Pala.pintar(w, k == f) end
    local r = Pala.rankingHunts()
    Pala.aviso("Foco " .. f:upper() .. (r[1] and ": a melhor e " .. r[1].titulo .. "." or "."), "ok")
    saveConfig()
  end
end
Pala.slider("trocaMin", "Morreu: evita a hunt %d min", 10, 180)
Pala.slider("naveOusadia", "Nave: hunts +%d%", 0, 150)
Pala.slider("naveTroca", "Nave morreu: evita %d min", 5, 120)
Pala.switch("evitarCheia", "Evitar hunt cheia", "Se outro player ficar na sua cave por 4 minutos, o piloto muda para a melhor livre")
macro(3000, function()
  local l = Pala.rankingHunts()
  local t = "Clique e ele vai (lvl " .. lvl() .. (Pala.grupoNave and Pala.grupoNave() > 1 and ", nave)" or ")")
  if info:getText() ~= t then info:setText(t) end
  for i, b in ipairs(botoes) do
    local h = l[i]
    b.hunt = h and h.nome
    local texto = h and (h.titulo .. (h.nota > 0 and "  " .. curto(h.nota) or "") .. (h.cheia and " *" or "")) or "--"
    if b:getText() ~= texto then
      b:setText(texto)
      local m = h and cfg.medidas[h.nome]
      if m and m.expH then b:setTooltip(curto(h.nota) .. " exp/h, " .. curto(m.goldH or 0) .. " gold/h, vida minima " .. tostring(m.hpMin) .. "%" .. (h.cheia and ", cheia agora" or "")) end
    end
  end
end)

-- ---------------------------------------------------------------- aprende enquanto caca
local r
local function zerar() r = nil end
macro(1000, function()
  if CaveBot.isOff() or isInPz() or Pala.indo() or Pala.medindo() or hppercent() <= 0 then return zerar() end
  local nome = atual()
  if not POR[nome] then return zerar() end
  if not r or r.nome ~= nome then r = { nome = nome, t = now, exp = Pala.expSessao(), gold = Pala.goldNave(), kills = Pala.kills or 0, hp = 100, n = 0, gente = 0, janela = now } end
  r.hp = math.min(r.hp, hppercent())
  r.n = r.n + 1
  for _, c in ipairs(getSpectators(false)) do
    if c:isPlayer() and not c:isLocalPlayer() and not Pala.aliado(c) then r.gente = r.gente + 1 break end
  end
  if now - r.janela >= 240000 then
    if cfg.evitarCheia and r.gente / r.n > 0.6 then
      deixar(nome)
      guardada = nil
      Pala.arquivo("piloto.txt", nome .. " cheia: outro player em " .. math.floor(r.gente / r.n * 100) .. "% do tempo")
    end
    r.janela, r.n, r.gente = now, 0, 0
  end
  local seg = (now - r.t) / 1000
  if seg >= 600 then -- a cada 10 min corrige o ranking com o que rendeu de verdade
    local ganho = Pala.expSessao() - r.exp
    if ganho > 0 then
      local m = cfg.medidas[nome]
      local velho = m and m.motivo == "ok" and m.expH and Pala.notaHunt(nome)
      local novo = ganho / seg * 3600
      local gold = math.max(0, Pala.goldNave() - r.gold) / seg * 3600
      if velho and m.tot and m.goldH then gold = (m.goldH + gold) / 2 end -- 10 min com ou sem um drop caro mudam muito: vale a media
      cfg.medidas[nome] = { motivo = "ok", quando = os.time(), lvl = lvl(), seg = seg, hpMin = r.hp,
        expH = velho and (velho + novo) / 2 or novo, goldH = gold, tot = true, tam = Pala.grupoNave and (Pala.grupoNave()) or 1, players = m and m.players,
        killsH = math.max(0, (Pala.kills or 0) - r.kills) / seg * 3600, mobs = m and m.mobs }
      Pala.compartilharMedida(nome)
    end
    zerar()
  end
end)

-- cada char anota a propria morte para bicho (vai no arquivo da nave); o lider junta as contas
local vivoAntes = hppercent() > 0
macro(250, function()
  local vivo = hppercent() > 0
  if vivoAntes and not vivo and not Pala.bossando() and not (Pala.quemMeMatou and Pala.quemMeMatou()) then
    local u = type(cfg.morteBicho) == "table" and cfg.morteBicho or nil
    if not u or os.time() - (tonumber(u.t) or 0) > 12 then local L = Pala.naveMC() and Pala.naveLider() cfg.morteBicho = { h = Pala.huntAqui() or L and L.cave or CaveBot.isOn() and atual() or nil, t = os.time() } saveConfig() end
  end
  vivoAntes = vivo
end)
function Pala.morteBicho() local u = cfg.morteBicho return type(u) == "table" and u.h and os.time() - (tonumber(u.t) or 0) < 600 and u or nil end
macro(3000, function()
  if Pala.naveMC() or hppercent() <= 0 or Pala.medindo() then return end
  local l = { Pala.morteBicho() }
  for _, s in ipairs(Pala.naveEstados()) do if type(s.mb) == "table" and s.mb.h then l[#l + 1] = s.mb end end
  for _, a in ipairs(l) do
    local n = 0
    for _, b in ipairs(l) do if b.h == a.h and math.abs((tonumber(b.t) or 0) - (tonumber(a.t) or 0)) <= 120 then n = n + 1 end end
    local ja = type(cfg.naveCaiu) == "table" and cfg.naveCaiu[a.h]
    if n >= 2 and os.time() - (tonumber(a.t) or 0) < 600 and not (ja and ja.t >= a.t - 120) then return Pala.huntBarrar(a.h, n) end
  end
end)

-- morreu: troca de hunt na hora e so volta depois do tempo do slider.
-- 2 mortes para monstro na mesma hunt: alem disso, so volta 25 levels acima
function Pala.huntMatou(pk)
  local nome = pk and Pala.huntAqui() or atual()
  if not POR[nome] then return end
  guardada, cfg.insistir = nil, nil
  deixar(nome, pk)
  if pk then avisarPk(nome) end
  Pala.arquivo("piloto.txt", "morte em " .. nome .. (pk and " para " .. pk or "") .. ": evitada ate " .. os.date("%H:%M", cfg.cheias[nome]))
  if pk then return end
  local p = cfg.perigo[nome]
  if not p or lvl() > p.lvl + 25 then p = { n = 0 } end
  p.n, p.lvl = p.n + 1, math.max(p.lvl or 0, lvl()) -- descer de level morrendo nao pode liberar a hunt mais cedo
  if type(cfg.mortesBicho) ~= "table" then cfg.mortesBicho = {} end
  table.insert(cfg.mortesBicho, os.time())
  while #cfg.mortesBicho > 40 do table.remove(cfg.mortesBicho, 1) end
  p.tam, p.t = Pala.grupoNave and (Pala.grupoNave()) or 1, os.time()
  cfg.perigo[nome] = p
end
