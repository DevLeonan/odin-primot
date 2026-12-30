-- BOSS COINS NUM CHAR SO (29/12, pedido do dono): acabou os bosses ou a missao diaria, o char encontra quem guarda no templo e passa tudo por TRADE.
-- Quem guarda: o nick de nave/cofre.json { para = nick } neste PC (pode ser char de OUTRO PC seu). Sem ele, o LIDER da nave deste PC.
-- NAO PODE PERDER. Nada vai para o chao, e o trade so e aceito quando tudo confere:
--   quem da:    ofereci so boss coin, estou em PZ, e do outro lado esta exatamente o nick que guarda
--   quem recebe: do outro lado esta o char que eu esperava, so com boss coin, e o que eu dei e so um item barato (o trade exige um item de cada lado)
-- Qualquer coisa diferente: recusa, e as coins ficam onde estavam. No fim os dois contam a mochila e anotam em cofre.txt
local EU = player:getName()
local COIN = 49368
local TROCO = { [3031] = 1, [283] = 1, [284] = 1, [285] = 1, [3577] = 1, [3578] = 1, [3582] = 1, [3583] = 1, [3585] = 1, [3586] = 1, [3587] = 1, [3589] = 1, [3592] = 1, [3593] = 1,
  [3595] = 1, [3596] = 1, [3600] = 1, [3601] = 1, [3602] = 1, [3606] = 1, [3607] = 1, [3723] = 1, [3725] = 1, [3492] = 1, [2920] = 1, [3035] = 2 } -- gold, frasco vazio, comida, minhoca, tocha; platinum so se nao tiver outro
local BASE = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/"
if cfg.cofre == nil then cfg.cofre = true end
if cfg.cofreV ~= 1 then cfg.cofreV, cfg.cofrePend = 1, "o que ja tenho" end
local function anota(t) Pala.arquivo("cofre.txt", t) end
local function ler(n)
  local ok, t = pcall(function() local a = BASE .. n .. ".json" return g_resources.fileExists(a) and json.decode(g_resources.readFileContents(a)) end)
  return ok and type(t) == "table" and t or nil
end
local A, lidoEm = {}, -1e9
local function ajuste() if now - lidoEm > 5000 then lidoEm, A = now, ler("cofre") or {} end return A end
local function gravar(t) A, lidoEm = t, now pcall(function() g_resources.writeFileContents(BASE .. "cofre.json", json.encode(t)) end) end
local function tem(l, n) for _, x in ipairs(type(l) == "table" and l or {}) do if tostring(x):lower() == n:lower() then return true end end return false end

-- ---------------------------------------------------------------- para quem vai
local function liderDaqui()
  local G = Pala.naveGrupo()
  local l = G and G.on and G.lider or nil
  if not l and Pala.naveSolo() then local g = ler("grupo") l = g and g.lider end -- cada um na sua: vale o lider que a nave tinha
  return type(l) == "string" and Pala.meuChar(l) and l or nil
end
local function destino() -- nick, e se ele esta em outro PC
  local para = ajuste().para
  if type(para) == "string" and #para > 1 then
    if para == EU then return end
    if Pala.meuChar(para) then return para, false end
    local l = Pala.naveMC() and liderDaqui() -- na nave o MC nao anda sozinho: passa para o lider, e o lider leva
    if l and l ~= EU then return l, false end
    return para, true
  end
  local l = liderDaqui()
  if l and l ~= EU then return l, false end
end
Pala.cofreDestino = destino
local function quantas()
  local n = 0
  for _, b in ipairs(Pala.bpsAbertas()) do for _, x in ipairs(b.c:getItems()) do if x:getId() == COIN then n = n + x:getCount() end end end
  return n
end
Pala.cofreQuantas = quantas
local function pilha() -- a maior pilha de coins a vista
  local m
  for _, b in ipairs(Pala.bpsAbertas()) do for _, x in ipairs(b.c:getItems()) do if x:getId() == COIN and (not m or x:getCount() > m:getCount()) then m = x end end end
  return m
end
local function troco() -- o que dou em troca: o mais barato, e a menor pilha
  local m, nota, bp
  for _, b in ipairs(Pala.bpsAbertas()) do
    for _, x in ipairs(b.c:getItems()) do
      local t = TROCO[x:getId()]
      if t and x:getCount() <= 100 then
        local n = t * 1000 + x:getCount()
        if not nota or n < nota then m, nota, bp = x, n, b.c end
      end
    end
  end
  -- 30/12: o Knight nao tinha gold, comida nem frasco, e o servidor so troca com um item de CADA lado: nenhum trade saia. Agora, sem nada barato, ele da
  -- UMA boss coin e recebe a pilha inteira. Essa uma fica com o char que passou e volta na proxima vez: nada sai dos seus chars
  if not m then
    for _, b in ipairs(Pala.bpsAbertas()) do
      for _, x in ipairs(b.c:getItems()) do if x:getId() == COIN and (not m or x:getCount() < m:getCount()) then m, bp = x, b.c end end
    end
  end
  return m, bp
end
-- duas pilhas pequenas: junta antes, para passar tudo num trade so. true = mexi, espera
local function juntar()
  local l = {}
  for _, b in ipairs(Pala.bpsAbertas()) do for i, x in ipairs(b.c:getItems()) do if x:getId() == COIN and x:getCount() < 100 then l[#l + 1] = { x = x, c = b.c, i = i, n = x:getCount() } end end end
  table.sort(l, function(a, b) return a.n < b.n end)
  if #l < 2 or l[1].n + l[2].n > 100 then return false end
  g_game.move(l[1].x, l[2].c:getSlotPosition(l[2].i - 1), l[1].n)
  return true
end

-- ---------------------------------------------------------------- sessao
local S -- { papel = "da" | "recebe" | "guia", com, longe, f = quero | vou | la, t, falhas, passei }
local T -- trade de agora: { t, antes, n, own, outro, aceitei }
local rem, falei = {}, {} -- char de outro PC -> { f, n, p, t }
local proxima, avisouTroco = now + 25000, -1e9
function Pala.cofreMarcar(motivo)
  if not cfg.cofre then return end
  cfg.cofrePend, proxima = motivo, math.min(proxima, now + 4000)
  saveConfig()
end
function Pala.cofreEstado() -- vai no arquivo da nave
  if not cfg.cofre or not S or S.papel == "guia" then return end
  return { p = S.papel == "da" and S.com or nil, r = S.papel == "recebe" and S.com or nil, f = S.f }
end
function Pala.cofreAtivo() return S ~= nil end
function Pala.cofreAnda() return S ~= nil and S.papel ~= "guia" and S.f == "la" end -- nave.lua: o MC para de seguir enquanto passa as coins
function Pala.cofreTexto() return S and (S.papel == "guia" and "BOSS COIN: esperando a nave" or S.papel == "da" and "BOSS COIN: passando para " .. S.com or "BOSS COIN: recebendo de " .. S.com) or nil end
Pala.tradeAberto = function() return S ~= nil end -- diaria.lua: nao desloga no meio
local function brigando()
  if hppercent() <= 0 or Pala.pvpAtivo() or Pala.revidando() or Pala.cacaAtiva() or type(cfg.caca) == "table" or Pala.socorroAjudando() then return true end
  local L = Pala.naveMC() and Pala.naveLider()
  return L and (L.pvp or L.soc or type(L.caca) == "table") and true or false
end
local function livre()
  if Pala.questAtiva() or cfg.questId or brigando() or Pala.bossando() or Pala.medindo() or Pala.explorando() or Pala.comprandoStamina() or Pala.recarregando or Pala.usando and #Pala.teclasDeAndar() > 0 then return false end
  local v = Pala.viagem()
  if v and v ~= "cave" then return false end
  local L = Pala.naveMC() and Pala.naveLider()
  if L and type(L.boss) == "table" and L.boss.ativa then return false end
  return Pala.naveMC() or Pala.cacando() or Pala.noTemplo() -- parado por voce fora do templo: nao tira do lugar
end
local function manda(quem, m, espera)
  if now - (falei[quem .. m:sub(1, 3)] or -1e9) < (espera or 9000) then return end
  falei[quem .. m:sub(1, 3)] = now
  Pala.partyMandar("B", m, { para = quem, ttl = 15000, sempre = true })
end
local function largar(motivo, ok)
  if T then pcall(function() g_game.rejectTrade() end) T = nil end
  if S then
    anota((ok and "" or "parei: ") .. motivo)
    if S.longe and not ok then manda(S.com, "fim", 3000) end
  end
  Pala.bpsFim("cofre")
  if Pala.donoDoPasso() == "cofre" then Pala.pararPassos() end
  S = nil
  if Pala.viagem() == "cofre" then Pala.viagemMudar("cave") end -- volta para a hunt
end
-- piloto.lua pergunta quando chega no templo com a viagem "cofre"
function Pala.cofreAcabou() return S == nil end
-- socorro.lua: no segundo do trade espera; antes disso a briga vem primeiro
function Pala.cofreSegura()
  if not S then return false end
  if T and now - T.t < 12000 then return true end
  largar("PvP: vou ajudar primeiro")
  proxima = now + 60000
  return false
end
local function ir()
  if Pala.naveMC() then return end -- o lider leva
  if Pala.indo() then Pala.cancelarIda() end
  if Pala.viagem() == "cave" then return Pala.viagemMudar("cofre") end
  if Pala.noTemplo() and not Pala.cacando() then return end -- ja estou la, parado por voce: fico parado depois
  Pala.voltarTemplo("boss coins" .. (S and S.com and (S.papel == "da" and " para " or " de ") .. S.com or " da nave"), "cofre")
end
local function comecar(papel, com, longe, f)
  S = { papel = papel, com = com, longe = longe, f = f, t = now, falhas = 0, passei = 0 }
  if f == "vou" then ir() end
end
local function outro(nome) -- o que o outro char esta fazendo
  if Pala.meuChar(nome) then
    local s = Pala.naveVivo(nome)
    if not s then return end
    local c = type(s.cof) == "table" and s.cof or {}
    return { f = c.f, p = c.p, r = c.r, pos = s.pos, pz = s.pz }
  end
  local r = rem[nome]
  return r and now - r.t < 60000 and r or nil
end
local function autorizado(nome) return tem(ajuste().de, nome) end -- so os chars dos seus outros PCs, um por um

-- ---------------------------------------------------------------- o trade
local function visivel() local c = getPlayerByName(S.com) return c and c:getPosition() and c:getPosition().z == posz() and c or nil end
local function soIsto(itens, quais)
  local n = 0
  for _, x in ipairs(type(itens) == "table" and itens or {}) do if type(quais) == "table" and not quais[x:getId()] or type(quais) == "number" and x:getId() ~= quais then return false end n = n + 1 end
  return n > 0
end
local function quantosNele(itens) local n = 0 for _, x in ipairs(itens) do n = n + x:getCount() end return n end
local function recusar(por)
  anota("RECUSEI o trade: " .. por)
  pcall(function() g_game.rejectTrade() end)
  if T then T.fim, T.recusei = T.fim or now, true end
  if S then S.falhas = S.falhas + 1 end
end
local function conferir() -- os dois lados chegaram: so aceita com tudo certo
  if not T or not S or not T.own or not T.outro or T.aceitei or T.fim then return end
  if not isInPz() then return recusar("fora de PZ") end
  if T.nome ~= S.com then return recusar("quem respondeu foi " .. tostring(T.nome) .. ", e nao " .. S.com) end
  if S.papel == "da" then
    if not soIsto(T.own, COIN) then return recusar("o que ofereci nao e so boss coin") end
  else
    local umaCoin = soIsto(T.own, COIN) and quantosNele(T.own) == 1
    if not soIsto(T.own, TROCO) and not umaCoin then return recusar("o que ofereci nao e item barato") end
    if not soIsto(T.outro, COIN) then return recusar(S.com .. " nao pos so boss coin") end
    T.n, T.dei = quantosNele(T.outro), umaCoin and 1 or 0
    if T.n <= T.dei then return recusar("ele so pos " .. T.n .. " boss coin") end
  end
  if S.papel == "da" then
    T.rec = soIsto(T.outro, COIN) and quantosNele(T.outro) or 0
    if T.rec >= quantosNele(T.own) then return recusar("troca de " .. quantosNele(T.own) .. " por " .. T.rec .. " boss coin") end
  end
  T.aceitei = now
  schedule(500, function() if T and T.aceitei and not T.fim and S then g_game.acceptTrade() end end)
end
local gb, raiz = modules.game_bot, modules.corelib
if gb.odinTradeCon then pcall(function() raiz.disconnect(g_game, gb.odinTradeCon) end) end -- a do bot anterior: senao cada recarga deixava uma copia na memoria
gb.odinTradeCon = {
  onOwnTrade = function(_, itens) if T then T.own = itens conferir() end end,
  onCounterTrade = function(nome, itens) if T then T.nome, T.outro = nome, itens conferir() end end,
  onCloseTrade = function() if T then T.fim = T.fim or now end end,
}
local ouco = pcall(function() raiz.connect(g_game, gb.odinTradeCon) end) -- sem ouvir o trade nao da para conferir nada: ai nao troco
-- separar 1: na mesma BP o servidor junta de volta na pilha (visto em 30/12). Vai para outra BP, onde nao tem nenhum igual
local function ondeSeparar(it, bp)
  local mesma = bp:getItemsCount() < bp:getCapacity() and bp or nil
  for _, b in ipairs(Pala.bpsAbertas()) do
    local igual = false
    for _, x in ipairs(b.c:getItems()) do igual = igual or x:getId() == it:getId() end
    if not igual and b.c:getItemsCount() < b.c:getCapacity() then return b.c end
  end
  return mesma
end
local function propor()
  local c = visivel()
  if not c then return end
  local it, bp
  if S.papel == "da" then
    if (S.juntei or 0) < 6 and juntar() then S.juntei, S.espera = (S.juntei or 0) + 1, now + 900 return end
    it = pilha()
    if it and it:getCount() < 2 then return end
  else it, bp = troco() end
  -- o trade leva a pilha inteira: separa UM so, senao o gold do Knight ia embora na primeira troca e faltava nas outras
  if S.papel == "recebe" and it and it:getCount() > 1 and (S.dividi or 0) < 3 then
    local para = ondeSeparar(it, bp)
    if para then
      S.dividi, S.espera = (S.dividi or 0) + 1, now + 900
      return g_game.move(it, para:getSlotPosition(para:getItemsCount()), 1)
    end
  end
  if S.papel == "recebe" and it and it:getId() == COIN and it:getCount() > 1 then it = nil end -- a pilha de boss coin nunca vai como troco
  if not it then
    if S.papel == "recebe" then
      S.semTroco = S.semTroco or now
      if now - avisouTroco > 600000 then
        avisouTroco = now
        anota("sem nenhum item barato para por no trade")
        Pala.aviso("BOSS COIN: ponha 1 gold ou 1 comida na mochila de " .. EU .. ". O trade precisa de um item de cada lado.", "perigo")
      end
    end
    return
  end
  T = { t = now, antes = quantas(), n = it:getCount() }
  g_game.requestTrade(it, c)
end
local function resultado() -- a janela fechou: conta a mochila
  local n, d = quantas(), T.antes
  local certo = S.papel == "da" and n <= d - T.n + (T.rec or 0) or S.papel == "recebe" and n >= d + T.n - (T.dei or 0) and T.aceitei ~= nil
  if not certo and now - T.fim < 2500 then return end
  if certo then
    S.passei, S.falhas, S.dividi, S.juntei = S.passei + T.n - (T.rec or 0) - (T.dei or 0), 0, 0, 0
    anota((S.papel == "da" and "PASSEI " .. T.n - (T.rec or 0) .. " boss coins para " or "RECEBI " .. T.n - (T.dei or 0) .. " boss coins de ") .. S.com .. " (tinha " .. d .. ", agora " .. n .. ")")
    S.ult = now
  else
    if not T.recusei then S.falhas = S.falhas + 1 end
    anota("o trade fechou sem passar nada (tinha " .. d .. ", agora " .. n .. ")" .. (T.aceitei and ", eu ja tinha aceitado" or ""))
  end
  T, S.espera = nil, now + 1500
end
local function negociar(o)
  if T then
    if T.fim then return resultado() end
    if now - T.t > 10000 then recusar("o outro lado nao respondeu em 10 s") end
    return
  end
  if now < (S.espera or 0) then return end
  local c = visivel()
  local q = c and c:getPosition() or o.pos
  if not q or q.z ~= posz() then return end
  local d = math.max(math.abs(q.x - posx()), math.abs(q.y - posy()))
  if d > 1 then
    if S.papel == "da" or Pala.naveMC() then Pala.liso({ x = q.x, y = q.y, z = q.z }, { prec = 1, dono = "cofre", raio = 60, tent = { {}, { ignoreCreatures = true } } }) end
    return
  end
  if Pala.donoDoPasso() == "cofre" then Pala.pararPassos() end
  if player:isWalking() then return end
  propor()
end

local function procurar() return (Pala.bpsBusca("cofre", function(c) for _, x in ipairs(c:getItems()) do if x:getId() == COIN and x:getCount() > 1 then return true end end end)) end -- uma so e o troco que ficou
local procurei = 0
-- ---------------------------------------------------------------- quem da
local function passo_da()
  local o = outro(S.com)
  if S.f == "quero" then
    if S.longe then manda(S.com, "quero;" .. math.max(1, quantas()), 20000) end
    if o and (o.r == EU and (o.f == "vou" or o.f == "la")) then S.f, S.t = "vou", now anota("indo passar boss coins para " .. S.com) return ir() end
    if now - S.t > 600000 then proxima = now + 300000 S = nil end -- ele esta ocupado: tento mais tarde, sem sair da hunt
    return
  end
  if S.longe then manda(S.com, S.f == "la" and "la;" .. posx() .. "," .. posy() .. "," .. posz() or "quero;1", 9000) end
  if S.f == "vou" then if Pala.noTemplo() then S.f, S.la = "la", now end return end
  if not Pala.noTemplo() then return largar("sai do templo") end
  if not o or o.r ~= EU then
    S.sumiu = S.sumiu or now
    if now - S.sumiu > 20000 and not T then largar(S.com .. " nao esta mais esperando") proxima = now + 600000 end
    if not T then return end
  else S.sumiu = nil end
  if not T and quantas() < 2 then
    -- nenhuma a vista: abre todas as BPs antes de dizer que acabou
    local r = procurar()
    if r == "procurando" or r == "achei" or now < (S.espera or 0) then return end
    local n = S.passei
    if r == "nao tem" or n > 0 then cfg.cofrePend = nil else proxima = now + 1800000 end
    if S.longe then manda(S.com, "fim", 0) end
    if n > 0 then Pala.aviso(n .. " boss coins entregues para " .. S.com .. ".", "ok") end
    largar("acabou: passei " .. n .. " boss coins para " .. S.com, true)
    if proxima < now then proxima = now + 60000 end
    return saveConfig()
  end
  if T or o and o.f == "la" then negociar(o or {}) end
end
-- ---------------------------------------------------------------- quem recebe
local function pedinte() -- o char que quer passar coins para mim
  for _, s in ipairs(Pala.meusChars()) do
    local v = s.nome ~= EU and Pala.naveVivo(s.nome)
    if v and type(v.cof) == "table" and v.cof.p == EU and v.cof.f then return s.nome, false end
  end
  for nome, r in pairs(rem) do if r.p == EU and r.f and r.f ~= "fim" and now - r.t < 45000 and autorizado(nome) then return nome, true end end
end
local function passo_recebe()
  local o = outro(S.com)
  if S.longe then manda(S.com, S.f == "la" and "aqui;" .. posx() .. "," .. posy() .. "," .. posz() or "vou;1", 9000) end
  if S.f == "vou" then if Pala.noTemplo() then S.f, S.la = "la", now end return end
  if not Pala.noTemplo() then return largar("sai do templo") end
  if T or o and o.f == "la" and o.p == EU then return negociar(o or {}) end
  if not o or o.p ~= EU or o.f == "fim" then
    S.sumiu = S.sumiu or now
    if now - S.sumiu > 3000 then
      local n, de = S.passei, S.com
      if n > 0 then Pala.aviso("RECEBI " .. n .. " boss coins de " .. de .. ". Tenho " .. quantas() .. ".", "ok") end
      local outroP, longe = pedinte()
      if outroP and outroP ~= de then anota("recebi " .. n .. " de " .. de) S = { papel = "recebe", com = outroP, longe = longe, f = "la", t = now, falhas = 0, passei = 0 } return end
      largar("acabou: recebi " .. n .. " boss coins de " .. de .. ", tenho " .. quantas(), true)
      if n > 0 and destino() then Pala.cofreMarcar("juntei da nave") end -- eu guardo so ate passar adiante
    end
  else S.sumiu = nil end
end
-- ---------------------------------------------------------------- o lider leva a nave
local function naveTroca() -- algum MC meu esta com uma entrega combinada
  if Pala.naveMC() or not Pala.naveOn() then return false end
  for _, n in ipairs(Pala.naveGrupo().membros or {}) do local s = Pala.naveVivo(n) if s and type(s.cof) == "table" and (s.cof.f == "vou" or s.cof.f == "la") then return true end end
  return false
end

macro(300, function()
  if not cfg.cofre or not ouco then if S then largar("desligado") end return end
  if S then
    if (Pala.parouCaveEm or -1e9) > S.t then proxima = now + 600000 return largar("voce parou o char") end
    if brigando() and not T then proxima = now + 60000 return largar("PvP") end
    if S.falhas >= 4 then proxima = now + 1800000 return largar("4 trades sem dar certo, tento de novo em 30 min. As coins continuam com o dono") end
    if S.semTroco and now - S.semTroco > 30000 then return largar("sem item para o trade") end
    if now - S.t > (S.f == "quero" and 700000 or 480000) and not T then proxima = now + 900000 return largar("demorou demais") end
    if S.papel == "guia" then if naveTroca() then S.vi = now elseif now - (S.vi or S.t) > 4000 then largar("a nave terminou", true) end return end
    if S.f ~= "quero" and S.f ~= "la" and not Pala.naveMC() and not Pala.noTemplo() and Pala.viagem() ~= "cofre" and now - S.t > 5000 then proxima = now + 300000 return largar("nao consegui ir ao templo") end
    if S.papel == "da" then return passo_da() end
    return passo_recebe()
  end
  if now < 0 or not livre() then return end
  local p, longe = pedinte()
  if p and (now > avisouTroco + 900000 or troco() ~= nil) then anota("vou receber boss coins de " .. p) return comecar("recebe", p, longe, "vou") end
  if naveTroca() then return comecar("guia", nil, nil, "vou") end
  if now < proxima then return end
  local d, l = destino()
  if not d then return end
  if not cfg.cofrePend then
    if Pala.noTemplo() and quantas() > 1 then cfg.cofrePend = "tinha na mochila" else proxima = now + 5000 return end
  end
  if not l and not Pala.naveVivo(d) then proxima = now + 30000 return end -- quem guarda nao esta no jogo
  if quantas() < 2 then -- nenhuma a vista: abre as BPs de dentro ANTES de tirar alguem da hunt
    local r = procurar()
    if r == "procurando" then return end
    if r ~= "achei" then
      procurei = procurei + 1
      Pala.bpsFim("cofre")
      if r == "nao tem" or procurei >= 3 then procurei, cfg.cofrePend = 0, nil anota("nao tenho boss coin para passar") else proxima = now + 1800000 end
      return
    end
  end
  procurei = 0
  comecar("da", d, l, "quero")
end)

-- ---------------------------------------------------------------- outros PCs
-- "B quero;n" quero passar | "B vou;1" combinado | "B la;x,y,z" "B aqui;x,y,z" cheguei | "B fim" | "B oferta" posso guardar as coins deste PC?
function Pala.cofreOuvir(nome, s)
  if not cfg.cofre or type(s) ~= "string" or #s > 60 or Pala.meuChar(nome) then return end
  local m, resto = s:match("^(%a+);?(.*)$")
  if m == "oferta" then
    if not Pala.ehAmigo(nome) then return end
    local a = ajuste()
    if a.para == nome or a.recusei == nome then return end
    if a.pediu ~= nome then
      a.pediu = nome
      gravar(a)
      Pala.aviso("BOSS COIN: " .. nome .. " quer guardar as coins deste PC. Aceitar: MENU, coluna GOLD.", "ok")
    end
    return
  end
  if not m or not (autorizado(nome) or nome == ajuste().para) then return end
  local x, y, z = resto:match("^(%d+),(%d+),(%d+)$")
  local f = m == "aqui" and "la" or m
  if f ~= "quero" and f ~= "vou" and f ~= "la" and f ~= "fim" then return end
  local guarda = nome == ajuste().para -- ele recebe, eu dou
  rem[nome] = { t = now, f = f, p = not guarda and EU or nil, r = guarda and f ~= "fim" and EU or nil, n = tonumber(resto), pos = x and { x = tonumber(x), y = tonumber(y), z = tonumber(z) } or rem[nome] and rem[nome].pos or nil }
end
local ofereci, nasci = {}, now
macro(5000, function() -- quem guarda oferece aos chars dos outros PCs autorizados, ate alguem de la aceitar e comecar a passar
  local a = ajuste()
  if not cfg.cofre or a.para ~= EU then return end
  for _, n in ipairs(type(a.de) == "table" and a.de or {}) do
    if not rem[n] and now - (ofereci[n] or nasci - 540000) >= 600000 then ofereci[n] = now return Pala.partyMandar("B", "oferta", { para = n, ttl = 30000, sempre = true }) end
  end
end)
function Pala.cofrePedido() local a = ajuste() return a.pediu and a.para ~= a.pediu and a.pediu or nil end
function Pala.cofreAceitar() local a = ajuste() if not a.pediu then return end a.para = a.pediu gravar(a) anota("boss coins deste PC vao para " .. a.para) Pala.cofreMarcar("aceitei") Pala.aviso("Boss coins deste PC vao para " .. a.para .. ".", "ok") end
function Pala.cofreRecusar() local a = ajuste() a.recusei, a.pediu = a.pediu, nil gravar(a) end
function Pala.cofreConfigurar(para, de) local a = ajuste() a.para, a.de = para, de gravar(a) anota("quem guarda: " .. tostring(para)) end -- ordem remota
function Pala.cofreBotao() -- texto do botao do menu
  local p = Pala.cofrePedido()
  if p then return "ACEITAR: COIN PARA " .. p:upper():sub(1, 12) end
  if not cfg.cofre then return "BOSS COIN: CADA UM GUARDA" end
  local d = destino()
  return d and "BOSS COIN PARA " .. d:upper():sub(1, 14) or "BOSS COIN: EU GUARDO"
end
function Pala.cofreClique()
  if Pala.cofrePedido() then return Pala.cofreAceitar() end
  cfg.cofre = not cfg.cofre
  if cfg.cofre then proxima = now + 3000 end
  Pala.aviso(cfg.cofre and "Boss coins: passa tudo para quem guarda." or "Boss coins: cada char guarda as suas.", "ok")
  saveConfig()
end
function Pala.cofreListar() -- ordem remota: o que ha nas mochilas
  local l = {}
  for _, b in ipairs(Pala.bpsAbertas()) do local t = {} for _, x in ipairs(b.c:getItems()) do t[#t + 1] = x:getId() .. "x" .. x:getCount() end l[#l + 1] = b.id .. "(" .. b.c:getItemsCount() .. "/" .. b.c:getCapacity() .. "): " .. table.concat(t, " ") end
  local d, lg = destino()
  anota("coins " .. quantas() .. ", destino " .. tostring(d) .. (lg and " (outro PC)" or "") .. ", pendente " .. tostring(cfg.cofrePend) .. ", troco " .. tostring(troco() and troco():getId()) .. ", " .. tostring(Pala.cofreTexto()))
  for _, t in ipairs(l) do anota("  bp " .. t) end
  local dedo, aneis = getInventoryItem(SlotFinger), {}
  for _, b in ipairs(Pala.bpsAbertas()) do for _, x in ipairs(b.c:getItems()) do local ok, s = pcall(function() return x:getClothSlot() end) if ok and s == SlotFinger then aneis[#aneis + 1] = x:getId() end end end
  anota("no dedo " .. (dedo and dedo:getId() or 0) .. ", aneis nas BPs: " .. table.concat(aneis, " "))
end
