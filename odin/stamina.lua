-- STAMINA: abaixo do limite, volta ao templo, puxa a alavanca, usa a potion e volta para a hunt
Pala.usarAba("Cave")
Pala.titulo("Stamina automatica", true)
for k, v in pairs({ staminaAuto = true, staminaMin = 34 }) do if cfg[k] == nil then cfg[k] = v end end
if cfg.stamina34 ~= true then cfg.stamina34 = true if cfg.staminaMin == 39 then cfg.staminaMin = 34 end end -- a potion da 9 h e o maximo e 42 h: usar com 34 h aproveita tudo
Pala.switch("staminaAuto", "Comprar stamina", "Volta ao templo, desce ate a alavanca, compra o stamina refiller (10kk do banco cada), usa e volta para a hunt. Na nave, vale para o char com menos stamina")
Pala.slider("staminaMin", "Abaixo de %d h", 1, 41)
if type(cfg.staminaMaxDia) ~= "number" then cfg.staminaMaxDia = 2 end
Pala.slider("staminaMaxDia", "No maximo %d por dia", 0, 10)
-- trava de gold: quantas este char ja comprou hoje. As guardadas na mochila nao contam
local function compradasHoje() local d = cfg.staminaDia return type(d) == "table" and d.d == os.date("%d/%m") and d.n or 0 end
local function anotarCompra() cfg.staminaDia = { d = os.date("%d/%m"), n = compradasHoje() + 1 } saveConfig() end

local POTION = { 11372, 11588 } -- a Full primeiro
local ALAVANCA = { x = 2052, y = 2042, z = 8 } -- embaixo do templo, a ultima da fileira: 1 stamina refiller por 10kk do banco
local ESCADA = { x = 2054, y = 2048, z = 7 } -- do templo para la
local function alavanca() return type(cfg.staminaAlav) == "table" and cfg.staminaAlav.x and cfg.staminaAlav or ALAVANCA end
local function precisa(min) return min < cfg.staminaMin * 60 end
cfg.staminaItem = nil -- a versao antiga "aprendia" o item e podia aprender errado: ai achava que tinha potion e nunca comprava
local function tenho() for _, id in ipairs(POTION) do if itemAmount(id) > 0 then return id end end end
local function quantas() local n = 0 for _, id in ipairs(POTION) do n = n + itemAmount(id) end return n end
-- POTION ESCONDIDA: com a mochila principal cheia ela cai numa BP de dentro, e BP fechada nao aparece para o client. Antes de viajar, de comprar
-- e depois de comprar, abre TODAS, uma por uma. Ja comprou 2 seguidas (10kk cada) porque a primeira caiu numa fechada
local busca = { fim = -1e9 } -- { fim = quando acabei de olhar tudo sem achar, ok = abri todas mesmo, livre = lugares vazios }
local uso, bebidas = nil, 0 -- uso = { t, n = quantas tinha, st = stamina antes }
local function temPotion(c) for _, x in ipairs(c:getItems()) do if table.contains(POTION, x:getId()) then return true end end end
local function esquecer() busca = { fim = -1e9 } Pala.bpsFim("stamina") end
local function procurando() -- true: ainda abrindo as BPs
  if not precisa(stamina()) then if busca.fim > 0 then esquecer() end return false end
  if now - busca.fim < 600000 then return false end
  if Pala.emPvp or Pala.revidando() then return true end
  local r = Pala.bpsBusca("stamina", temPotion)
  if r == "procurando" or r == "achei" then return true end
  busca = { fim = now, ok = r == "nao tem", livre = Pala.bpsLivre(), por = Pala.bpsMotivo() }
  Pala.bpsFim("stamina")
  return false
end
function Pala.staminaLimite() local d = cfg.staminaDia return type(d) == "table" and d.d == os.date("%d/%m") and d.n >= cfg.staminaMaxDia end -- ja gastou o que podia hoje
function Pala.staminaEstoque() -- 0 = com certeza nao tenho
  local n = quantas()
  return n > 0 and n or cfg.staminaAuto and precisa(stamina()) and now - busca.fim >= 600000 and 1 or 0
end

-- voce mostra a alavanca uma vez: aperta o botao e clica nela
if not cfg.staminaV3 then cfg.staminaV3, cfg.staminaTenta = true, nil end
if type(cfg.staminaTenta) == "number" and cfg.staminaTenta > os.time() then Pala.staminaFalhou = now + math.min(21600, cfg.staminaTenta - os.time()) * 1000 end
Pala.botao("Comprar agora", function() Pala.staminaFalhou, cfg.staminaTenta = nil, nil Pala.aviso("Stamina: tento de novo assim que estiver no templo.") end):setTooltip("Colocou gold no banco? Clique aqui para nao esperar 1 h")
local gravando = 0
Pala.botao("Gravar alavanca", function() gravando = now + 30000 Pala.aviso("Agora use a alavanca da stamina (30 s).") end):setTooltip("So se ele puxar a alavanca errada: clique aqui e depois use a certa")
onUse(function(p)
  if now > gravando or p.x == 0xFFFF then return end
  gravando = 0
  cfg.staminaAlav = { x = p.x, y = p.y, z = p.z }
  Pala.aviso("Alavanca gravada em " .. p.x .. "," .. p.y .. ".", "ok")
end)

-- alguem precisa e da para resolver?
function Pala.staminaPrecisa()
  if not alavanca() or now < (Pala.staminaFalhou or -1) then return false end
  if precisa(stamina()) then return not tenho() and now - busca.fim < 600000 and compradasHoje() < cfg.staminaMaxDia end -- so viaja depois de procurar uma escondida
  for _, s in ipairs(Pala.naveEstados()) do if s.stam and precisa(s.stam) and (s.stp or 0) == 0 and not s.stlim then return true end end
  return false
end

-- com a potion na bp nao precisa viajar nem comprar. UMA por vez, e so abaixo do limite: depois de usar espera a stamina subir
local function beber()
  if not precisa(stamina()) then return false end
  local id = tenho()
  Pala.bpsSegurar("stamina")
  if uso then
    if stamina() > uso.st + 30 then uso = nil return true end -- subiu: se ainda falta, a proxima volta usa outra
    if quantas() < uso.n and now - uso.t < 30000 then return true end -- ja bebeu, o servidor ainda nao avisou a stamina nova
    if now - uso.t < 10000 then return true end -- ja cliquei: nao clica de novo antes de ter certeza de que nao pegou
  end
  if not id then return false end
  uso = { t = now, n = quantas(), st = stamina() }
  bebidas = bebidas + 1
  -- o stamina refiller e de uso direto (clique direito, usar). Se nao pegar, na vez seguinte tenta "usar em mim"
  local item = findItem(id)
  if item and bebidas % 3 ~= 0 then g_game.use(item) else g_game.useInventoryItemWith(id, player, -1) end
  return true
end
macro(500, function()
  if not cfg.staminaAuto or hppercent() <= 0 or not precisa(stamina()) then return end
  if tenho() then beber() else procurando() end
end)

-- ---------------------------------------------------------------- banco: o char mais rico completa o que falta para o mais pobre
-- So entre os SEUS chars deste computador, so o valor que falta para a potion, e o "yes" so sai se o NPC repetir o nome e o valor certos.
if cfg.staminaDoar == nil then cfg.staminaDoar = true end
Pala.switch("staminaDoar", "Dividir gold", "Faltou gold para bless, stamina ou outra compra: o seu char com mais dinheiro transfere pelo Oswaldo. Se ninguem com dinheiro estiver no templo, o mais rico volta, transfere e retoma a hunt")
local PRECO = 10000000
local OSWALDO = { x = 2052, y = 2051, z = 7 } -- na frente do balcao
local saldo, saldoEm, perguntou = tonumber(cfg.saldoVisto), -1e9, -1e9 -- lembra o ultimo saldo quando o bot recarrega
local leva, levando, atendidos = nil, nil, {} -- estou longe e sou eu quem vai levar | pedido que me trouxe ao templo | pedidos que ja paguei
local pede, doacao, doou = nil, nil, nil -- pedido meu | transferencia que estou fazendo | ultima que fiz
local function numero(t) return tonumber((tostring(t):gsub("[^%d]", ""))) end
onTextMessage(function(_, t)
  local v = t:match("^You have ([%d,%.]+) gold") or t:match("balance is now ([%d,%.]+)")
  if v then
    saldo, saldoEm = numero(v), now
    cfg.saldoVisto = saldo
    local hoje = os.date("%d/%m")
    if type(cfg.saldoDia) ~= "table" or cfg.saldoDia.d ~= hoje then cfg.saldoDia = { d = hoje, v = saldo } end
    Pala.avisarPresenca()
  end
end)
local function verSaldo() if now - perguntou > 3500 then perguntou = now say("!balance") end end
function Pala.pedirSaldo() if now - saldoEm > 60000 then verSaldo() end end
macro(5000, function() if hppercent() > 0 and not Pala.emPvp and now - saldoEm > 900000 and now - perguntou > 60000 then verSaldo() end end) -- o MENU mostra o gold de todos
function Pala.bancoEstado()
  return { gold = saldo, ini = type(cfg.saldoDia) == "table" and cfg.saldoDia.v or nil, stam = quantas(), fresco = now - saldoEm < 300000 or nil, templo = Pala.noTemplo() or nil, livre = stamina() >= cfg.staminaMin * 60 and saldo or saldo and saldo - PRECO or nil, pede = pede, doou = doou, doando = doacao and doacao.id or nil, leva = leva }
end
-- quanto este char pode dar. Valor pequeno (bless) nao respeita a reserva da stamina: sem bless ninguem caca
local PEQUENO = 1000000
local function podeDar(b, valor) return valor <= PEQUENO and tonumber(b.gold) or tonumber(b.livre) or 0 end
local function euPosso(valor) return saldo and (valor <= PEQUENO and saldo or stamina() >= cfg.staminaMin * 60 and saldo or saldo - PRECO) or 0 end
local MOEDAS, depositei = { 3043, 3035, 3031 }, -1e9
local function guardarMoedas() -- o banco so transfere o que esta no banco: deposita o que esta na mochila antes
  if now - depositei < 120000 then return false end
  for _, id in ipairs(MOEDAS) do if itemAmount(id) > 0 then depositei, saldoEm, perguntou = now, -1e9, now - 1500 say("!depositall") schedule(2200, function() saldoEm = -1e9 end) return true end end
  return false
end
-- quem doa: entre os que estao no templo e tem de sobra, o mais rico
local function souDoador(valor, de, id)
  local eu = now - saldoEm < 300000 and euPosso(valor) or 0
  if eu < valor then return false end
  for _, s in ipairs(Pala.meusChars()) do
    local b = s.banco
    if b and b.doando == id then return false end
    if s.nome ~= de and b and b.templo and b.fresco and podeDar(b, valor) >= valor and (podeDar(b, valor) > eu or podeDar(b, valor) == eu and s.nome < player:getName()) then return false end
  end
  return true
end
local ouvidos = {}
-- o "hi" e no chat local; depois disso o NPC so escuta na aba NPCs
local function falarNpc(t, local_) if local_ then say(t) else g_game.talkChannel(11, 0, t) end end
onTalk(function(nome, _, _, texto) if doacao and nome == "Oswaldo" then doacao.ouvi = { t = now, texto = tostring(texto) } table.insert(ouvidos, tostring(texto)) end end)
local vi = {}
macro(500, function()
  if not cfg.staminaDoar or not Pala.noTemplo() then doacao = nil return end
  if not doacao then
    for _, s in ipairs(Pala.meusChars()) do
      local p = s.banco and s.banco.pede
      if p and p.valor and p.valor > 0 and p.valor <= PRECO and not atendidos[p.id] and Pala.meuChar(s.nome) then
        if guardarMoedas() then return end
        if not saldo or now - saldoEm > 300000 then verSaldo() return end
        vi[p.id] = vi[p.id] or now
        if now - vi[p.id] < 3000 then return end -- da tempo de todos verem o saldo de todos: so um transfere
        if souDoador(p.valor, s.nome, p.id) then
          atendidos[p.id] = true
          ouvidos = {}
          doacao = { id = p.id, para = s.nome, valor = p.valor, passo = 0, t = now, fala = -1e9 }
          Pala.aviso("Transferindo " .. p.valor .. " gold para " .. s.nome .. " (" .. tostring(p.motivo or "stamina") .. ").", "ok")
          return
        end
      end
    end
    return
  end
  local d = doacao
  if now - d.t > 40000 then
    Pala.arquivo("banco.txt", "desisti: " .. d.valor .. " para " .. d.para .. ", passo " .. d.passo .. ". Ouvi: " .. table.concat(ouvidos, " | "))
    doacao = nil
    return
  end
  if getDistanceBetween(pos(), OSWALDO) > 1 then
    if now - (d.andou or -1e9) > 1200 then d.andou = now autoWalk(OSWALDO, 40, { ignoreNonPathable = true, precision = 1 }) end
    return
  end
  local respondeu = d.ouvi and d.ouvi.t > d.fala
  if d.passo > 0 and not (respondeu and now - d.ouvi.t > 400) and now - d.fala < 4000 then return end
  if d.passo == 4 then -- so confirma se ele repetiu o nome e o valor certos
    local t = respondeu and d.ouvi.texto:lower() or ""
    if not t:find(d.para:lower(), 1, true) or not tostring(numero(t) or ""):find(tostring(d.valor), 1, true) then
      falarNpc("no")
      if (d.vez or 1) < 2 then d.passo, d.vez, d.t, d.fala, ouvidos = 0, 2, now, now, {} return end -- o "yes" nao saiu: tenta mais uma vez
      Pala.arquivo("banco.txt", "NAO confirmei: " .. d.valor .. " para " .. d.para .. ". Ouvi: " .. table.concat(ouvidos, " | "))
      doacao = nil
      return
    end
  end
  if d.passo == 5 then
    Pala.arquivo("banco.txt", "transferi " .. d.valor .. " para " .. d.para .. ". Ouvi: " .. table.concat(ouvidos, " | "))
    doou = { id = d.id, valor = d.valor }
    doacao, saldoEm = nil, -1e9
    Pala.avisarPresenca()
    return
  end
  d.passo = d.passo + 1
  d.fala = now
  falarNpc(({ "hi", "transfer", tostring(d.valor), d.para, "yes" })[d.passo], d.passo == 1)
end)

-- ---------------------------------------------------------------- faltou gold para qualquer coisa
-- Quem esta sem gold pede; quem esta no templo paga. Ninguem la com dinheiro: o mais rico larga a hunt, paga e volta.
-- Pede o preco que o servidor disse; sem preco na mensagem, 1kk, depois 4kk, depois 5kk (nunca passa de 10kk por motivo)
local DEGRAU = { 1000000, 4000000, 5000000 }
local DEGRAU_BLESS = { 300000, 1000000, 4000000 } -- o bless custa uns 140k no level 490
local function degrau(motivo) return motivo == "o bless" and DEGRAU_BLESS or DEGRAU end
local geral, vezes, desistiu = nil, {}, {}
local function pedidoVivo(id)
  for _, s in ipairs(Pala.meusChars()) do local p = s.banco and s.banco.pede if p and p.id == id then return p, s end end
end
local function alguemTem(valor) -- false so quando sei o saldo de todos e ninguem tem
  for _, s in ipairs(Pala.meusChars()) do local b = s.banco if b and (not b.fresco or podeDar(b, valor) >= valor) then return true end end
  return false
end
local function precoNoTexto(t)
  local n, k = tostring(t or ""):lower():match("(%d[%d%.,]*)%s*(k*)")
  local v = numero(n or "")
  if v and #k == 2 then v = v * 1000000 elseif v and #k == 1 then v = v * 1000 end
  return v and v >= 10000 and v <= PRECO and v or nil
end
function Pala.esperandoGold() return geral ~= nil end
function Pala.faltouGold(motivo, texto)
  if geral then return true end
  if not cfg.staminaDoar or pede or now < (desistiu[motivo] or -1) or #Pala.meusChars() == 0 then return false end
  if (vezes[motivo] or 0) >= #DEGRAU then vezes[motivo], desistiu[motivo] = nil, now + (motivo == "o bless" and 120000 or 3600000) return false end
  geral = { motivo = motivo, preco = precoNoTexto(texto), t = now }
  saldoEm = -1e9
  Pala.arquivo("banco.txt", "faltou gold para " .. motivo .. ". Servidor: " .. tostring(texto))
  Pala.aviso("Faltou gold para " .. motivo .. ": pedindo para os seus outros chars.", "perigo")
  return true
end
local function fimDoPedido(ok)
  if ok then vezes[geral.motivo], Pala.goldChegou = (vezes[geral.motivo] or 0) + 1, now
  else
    desistiu[geral.motivo] = now + (geral.motivo == "o bless" and 60000 or 1800000)
    Pala.aviso("Nenhum char seu conseguiu mandar gold para " .. geral.motivo .. ". Tento de novo em " .. (geral.motivo == "o bless" and "1" or "30") .. " min.", "perigo")
  end
  geral, pede = nil, nil
  Pala.avisarPresenca()
end
macro(500, function()
  if not geral then return end
  if not cfg.staminaDoar or now - geral.t > 240000 then return fimDoPedido(false) end
  if pede then
    for _, s in ipairs(Pala.meusChars()) do
      local x = s.banco and s.banco.doou
      if x and x.id == pede.id then saldoEm = -1e9 return fimDoPedido(true) end
    end
    if now - geral.t > 12000 and not geral.baixou and not alguemTem(pede.valor) then -- ninguem tem tudo isso: pede o que o mais rico pode dar
      local m = 0
      for _, s in ipairs(Pala.meusChars()) do m = math.max(m, s.banco and tonumber(s.banco.gold) or 0) end
      geral.baixou = true
      m = math.floor(m * 0.7)
      if m >= 30000 and m < pede.valor then
        pede = { id = player:getName() .. os.time() .. "b", valor = m, motivo = geral.motivo, quando = os.time() }
        geral.t = now
        Pala.avisarPresenca()
        return
      end
    end
    if now - geral.t > 40000 and not alguemTem(pede.valor) then fimDoPedido(false) end
    return
  end
  if guardarMoedas() then return end
  if not saldo or now - saldoEm > 60000 then return verSaldo() end
  local v = geral.preco and geral.preco - saldo or degrau(geral.motivo)[(vezes[geral.motivo] or 0) + 1]
  if v <= 0 or not geral.preco and saldo >= PRECO then -- tem no banco e mesmo assim recusou: transferir nao resolve
    Pala.arquivo("banco.txt", geral.motivo .. ": o banco ja tem " .. saldo .. ", transferir nao resolve")
    return fimDoPedido(false)
  end
  pede = { id = player:getName() .. os.time(), valor = v, motivo = geral.motivo, quando = os.time() }
  Pala.avisarPresenca()
end)
-- !bless de qualquer origem (ao logar, digitado, hotkey): faltou gold, pede e compra assim que chegar. A ida para a hunt e a nave cuidam das delas
local blessPede, blessVez = false, -1e9
onTextMessage(function(_, texto)
  if now - (Pala.disseBless or -1e9) > 4000 then return end
  local r = Pala.lerBless(texto)
  if r == "ok" then vezes["o bless"], blessPede, desistiu["o bless"] = nil, false, nil
  elseif r == "sem" and not Pala.indo() and not Pala.naveMC() then
    blessPede = true
    Pala.faltouGold("o bless", texto)
  end
end)
macro(1000, function()
  if not blessPede or geral or hppercent() <= 0 then return end
  if Pala.indo() or Pala.naveMC() or not Pala.noTemplo() then blessPede = false return end
  local chegou = now - (Pala.goldChegou or -1e9) < 20000
  if now - blessVez < (chegou and 4000 or 65000) then return end
  blessVez = now
  say("!bless")
end)
-- qualquer outra recusa por dinheiro no templo (compra, viagem, alavanca)
onTextMessage(function(_, texto)
  if geral or not Pala.noTemplo() or Pala.comprandoStamina() then return end
  local t = texto:lower()
  if t:find("^you see") or t:find("^loot") or t:find("autoloot") or t:find("balance") or t:find("bless") then return end
  if not (t:find("money") or t:find("gold") or t:find("dinheiro")) then return end
  if t:find("enough") or t:find("n't have") or t:find("not have") or t:find("insuficiente") or t:find("suficiente") or t:find("sem dinheiro") or t:find("nao tem") or t:find("n\227o tem") or t:find("nao possui") or t:find("n\227o possui") then
    Pala.faltouGold("a compra", texto)
  end
end)

-- longe do templo: alguem pediu e la ninguem pode pagar. O mais rico vai (na nave, vai a nave inteira)
local function levar(id, para)
  if CaveBot.isOff() and not Pala.bossando() and not Pala.naveMC() and not Pala.voltando() and not Pala.indo() and not Pala.medindo() and not Pala.revidando() and not Pala.emPvp and not isInFight() and not Pala.usando(30000) then -- parado em outro lugar: vai la e volta a ficar parado
    levando = id
    return Pala.irTemplo()
  end
  if Pala.naveMC() or not cfg.afk or CaveBot.isOff() or Pala.voltando() or Pala.indo() or Pala.medindo() or Pala.revidando() or Pala.emPvp then return end
  levando = id
  Pala.voltarTemplo("levar gold para " .. para, "cave")
end
function Pala.doandoGold() -- a saida do templo espera a transferencia
  if doacao then return true end
  if not levando then return false end
  if atendidos[levando] or not pedidoVivo(levando) then levando = nil return false end
  return true
end
local viLonge = {}
macro(2000, function()
  leva = nil
  if not cfg.staminaDoar or Pala.noTemplo() or doacao then return end
  local nave = {}
  for _, s in ipairs(Pala.naveEstados()) do if s.nome then nave[s.nome] = true end end
  for _, s in ipairs(Pala.meusChars()) do
    local id = nave[s.nome] and s.banco and s.banco.leva
    local p, quem = nil, nil
    if id then p, quem = pedidoVivo(id) end
    if p then return levar(id, quem.nome) end
  end
  for _, s in ipairs(Pala.meusChars()) do
    local p = s.banco and s.banco.pede
    if p and p.valor and p.valor > 0 and p.valor <= PRECO and not atendidos[p.id] and Pala.meuChar(s.nome) and os.time() - (p.quando or 0) >= 15 then
      if not saldo or now - saldoEm > 240000 then verSaldo() return end
      viLonge[p.id] = viLonge[p.id] or now
      if now - viLonge[p.id] < 6000 then return end -- da tempo de todos dizerem o saldo
      if guardarMoedas() then return end
      local eu = euPosso(p.valor)
      if eu < p.valor then return end
      for _, o in ipairs(Pala.meusChars()) do
        local b = o.banco
        if b and b.doando == p.id then return end
        local dele = b and podeDar(b, p.valor) or 0
        if o.nome ~= s.nome and b and b.fresco and dele >= p.valor and (b.templo or dele > eu or dele == eu and o.nome < player:getName()) then return end
      end
      leva = p.id
      Pala.avisarPresenca()
      return levar(p.id, s.nome)
    end
  end
end)

-- ---------------------------------------------------------------- compra
local c
local resposta
onTextMessage(function(_, t) if c and c.puxou and now - c.puxou < 1500 and not t:find("hitpoints") and not t:find("^You see") then resposta = (resposta and resposta .. " / " or "") .. t end end)
function Pala.comprandoStamina() return c ~= nil or doacao ~= nil end
-- tenho os 10kk? Sem isso nem desce: pede para o char mais rico e espera
local function dinheiro()
  if saldo and now - saldoEm < 60000 and saldo >= PRECO then pede = nil return true end
  if pede then
    for _, s in ipairs(Pala.meusChars()) do
      local x = s.banco and s.banco.doou
      if x and x.id == pede.id then pede, saldoEm, c.recebi = nil, -1e9, true Pala.avisarPresenca() break end
    end
  end
  if not saldo or now - saldoEm > 60000 then verSaldo() return false end
  if not cfg.staminaDoar then return true end -- tenta puxar e o servidor responde
  if geral then return false end
  if not pede then
    pede = { id = player:getName() .. os.time(), valor = PRECO - saldo, motivo = "stamina", quando = os.time() }
    c.pediu = now
    Pala.arquivo("piloto.txt", "stamina: faltam " .. pede.valor .. " gold, pedi para os outros chars")
    Pala.avisarPresenca()
  end
  return false
end
local function acabou() if not (c and c.conferir) then cfg.staminaCompra = nil end c, pede = nil, nil Pala.avisarPresenca() end -- parou no meio de uma compra: lembra dela por 15 min
local function demorou() -- pedi gold e nao veio: 4 min (o char rico pode estar vindo da hunt), ou 40 s se ninguem tem
  return pede ~= nil and c.pediu ~= nil and (now - c.pediu > 240000 or now - c.pediu > 40000 and not alguemTem(pede.valor))
end
local function comprar() -- true quando acabou (deu certo ou desistiu)
  if not alavanca() or not cfg.staminaAuto then return true end
  if not c then
    if not precisa(stamina()) then return true end
    c = { t = now, puxadas = 0, min = stamina() }
    esquecer() -- antes de gastar 10kk olha todas as BPs de novo, agora
    local x = cfg.staminaCompra -- o bot recarregou no meio de uma compra: confere ela antes de puxar outra vez
    if type(x) == "table" and os.time() - (x.ts or 0) < 900 then c.conferir, c.antes, c.puxou, c.puxadas = now, x.saldo, now - 1500, 1 end
    Pala.arquivo("piloto.txt", "stamina " .. math.floor(stamina() / 60) .. "h: comprando, " .. quantas() .. " na bp" .. (c.conferir and ", conferindo a compra anterior" or ""))
  end
  if not precisa(stamina()) then -- passou do limite: acabou, mesmo se sobrou potion na bp
    if c.conferir and stamina() > (c.stPux or c.min) + 30 then c.conferir = nil anotarCompra() end -- a compra chegou e ja foi bebida
    Pala.arquivo("piloto.txt", "stamina agora " .. math.floor(stamina() / 60) .. "h" .. (resposta and ". Servidor: " .. resposta or ""))
    acabou()
    return true
  end
  local recusou = tostring(resposta):lower():find("need %d+ ?kk") ~= nil
  if recusou then c.conferir, cfg.staminaCompra = nil, nil end -- nao cobrou nada
  local semGold = recusou or demorou()
  if semGold and posz() == 8 and cfg.staminaDoar and not c.subiu then -- acabou o gold no meio: volta ao templo e pede
    c.subiu, resposta, saldoEm, c.t = true, nil, -1e9, now
    say("!templo")
    return
  end
  if semGold or now - c.t > 100000 and not pede or demorou() or (c.puxadas >= 2 or (c.compradas or 0) >= 6) and not c.conferir and now - (c.puxou or 0) > 3000 or c.perdida then
    local h = c.perdida and not c.duvida and 6 or 1 -- pagou e a potion nao apareceu: nao arrisca pagar de novo tao cedo
    Pala.staminaFalhou = now + h * 3600000
    cfg.staminaTenta = os.time() + h * 3600 -- lembra mesmo se o bot recarregar
    Pala.arquivo("piloto.txt", "stamina: nao deu. Servidor: " .. tostring(resposta))
    Pala.aviso(semGold and "SEM GOLD para a stamina: o banco de " .. player:getName() .. " precisa de 10kk. Tento de novo em 1 h." or "Nao consegui a stamina: " .. tostring(resposta or "sem resposta") .. ". Tento de novo em " .. h .. " h.", "perigo")
    acabou()
    return true
  end
  if tenho() or c.conferir and c.stPux and stamina() > c.stPux + 30 then
    if c.conferir then c.conferir, c.puxadas, c.compradas, cfg.staminaCompra = nil, 0, (c.compradas or 0) + 1, nil anotarCompra() end -- chegou
    beber()
    return
  end
  if uso and now - uso.t < 30000 and quantas() < uso.n and stamina() <= uso.st + 30 then return end -- acabei de beber: espera a stamina subir
  if c.conferir and now - c.conferir > 1000 and not c.procurei then c.procurei, c.olhadas = now, 0 esquecer() end -- a que comprei cai na BP que tiver lugar: olha todas
  if procurando() then return end
  if c.conferir and c.procurei and busca.fim > c.procurei and c.vistaEm ~= busca.fim then -- terminei de olhar todas e ela nao esta em nenhuma
    c.vistaEm, c.olhadas = busca.fim, c.olhadas + 1
    c.certeza = (c.certeza or 0) + (busca.ok and 1 or 0)
  end
  if c.conferir and c.olhadas and c.olhadas < 3 then -- o servidor pode demorar: olha 3 vezes antes de concluir qualquer coisa
    if now - busca.fim > 2500 then esquecer() end
    return
  end
  if not c.conferir and compradasHoje() >= cfg.staminaMaxDia then
    Pala.arquivo("piloto.txt", "stamina: ja comprei " .. compradasHoje() .. " hoje, nao compro mais")
    acabou()
    return true
  end
  if not c.conferir and busca.fim < (c.puxou or -1e9) then esquecer() return end -- ja puxei nesta compra: so puxa outra depois de olhar todas DE NOVO
  if not c.conferir and (not busca.ok or busca.livre <= 0) then -- nao consegui abrir todas, ou nao tem lugar para a potion cair: nao gasta os 10kk
    c.tentei = (c.tentei or 0) + 1
    if not busca.ok and c.tentei < 4 then esquecer() return end
    local por = busca.ok and "TODAS as BPs estao cheias" or "nao consegui abrir todas as BPs (" .. tostring(busca.por) .. ")"
    Pala.arquivo("piloto.txt", "stamina: nao comprei, " .. por)
    Pala.aviso("Stamina: " .. por .. ". Nao comprei para nao perder os 10kk. Tento de novo em 30 min.", "perigo")
    Pala.staminaFalhou, cfg.staminaTenta = now + 1800000, os.time() + 1800
    acabou()
    return true
  end
  -- UMA compra so: puxou a alavanca, espera a potion. Nao apareceu? Pergunta o saldo: se os 10kk sairam, ja comprou e NUNCA puxa de novo
  if c.conferir then
    -- o saldo sozinho nao prova nada: em 27/12 o banco respondeu o valor velho e ele puxou de novo. Para puxar outra vez precisa de tudo junto:
    -- 3 olhadas em todas as BPs, saldo pedido bem depois da puxada e igual, e nenhuma outra puxada nesta compra
    if saldoEm < math.max(c.conferir + 12000, busca.fim) then
      if now - c.conferir < 60000 then verSaldo() return end
      c.perdida = "sem resposta do banco"
    elseif c.antes and saldo and saldo <= c.antes - PRECO * 0.5 then
      if now - c.conferir < 15000 then return end -- cobrou: da mais um tempo para a potion aparecer na bp
      c.perdida = "o servidor cobrou, mas nao achei a potion na bp"
    elseif c.puxadas >= 1 or (c.certeza or 0) < 3 or not (c.antes and saldo and saldo >= c.antes) then c.perdida, c.duvida = "nao tenho certeza se cobrou", true
    else c.conferir, c.procurei, c.olhadas, c.certeza, cfg.staminaCompra = nil, nil, nil, nil, nil end -- nao cobrou mesmo: a alavanca nao pegou, pode puxar
    if c.perdida then resposta = c.perdida anotarCompra() end -- na duvida conta como comprada: o maximo por dia segura o prejuizo
    return
  end
  if posz() == 7 and not dinheiro() then return end
  local a = alavanca()
  if a.z == 8 and posz() == 7 then -- desce a escada do templo
    if now - (c.andou or -1e9) > 1200 and not player:isWalking() then
      c.andou = now
      autoWalk(ESCADA, 100, { ignoreNonPathable = true, precision = 0, allowUnseen = true, allowOnlyVisibleTiles = false })
    end
    return
  end
  if a.z ~= posz() or getDistanceBetween(pos(), a) > 1 then
    if now - (c.andou or -1e9) > 1200 and not player:isWalking() then
      c.andou = now
      autoWalk(a, 100, { ignoreNonPathable = true, precision = 1, allowUnseen = true, allowOnlyVisibleTiles = false })
    end
    return
  end
  if now - (c.puxou or -1e9) < 2000 then return end
  local tile = g_map.getTile(a)
  local x = tile and tile:getTopUseThing()
  if x then
    c.puxou, c.puxadas, c.conferir, c.antes, c.procurei, c.stPux, resposta = now, c.puxadas + 1, now, saldo, nil, stamina(), nil
    c.olhadas, c.certeza, c.t = nil, nil, now
    cfg.staminaCompra = { ts = os.time(), saldo = saldo }
    saveConfig() -- se o bot recarregar agora, ele sabe que ja puxou
    Pala.arquivo("piloto.txt", "stamina: puxei a alavanca, saldo " .. tostring(saldo))
    g_game.use(x)
  end
end
local esperaMcs
function Pala.comprarStamina()
  if not comprar() then esperaMcs = nil return false end
  esperaMcs = esperaMcs or now
  for _, s in ipairs(Pala.naveEstados()) do if s.stam and precisa(s.stam) and (s.stp or 0) == 0 and not s.stlim and now - esperaMcs < 260000 then return false end end -- os MCs compram a deles
  esperaMcs = nil
  return true
end
macro(300, function()
  if Pala.questAtiva() and not c then return end
  if not cfg.staminaAuto or not Pala.naveMC() then if Pala.naveMC() then c = nil elseif c and not Pala.voltando() then acabou() end return end
  if c or Pala.noTemplo() and precisa(stamina()) and (tenho() or not Pala.staminaLimite()) and now > (Pala.staminaFalhou or -1) and alavanca() then comprar() end
end)
