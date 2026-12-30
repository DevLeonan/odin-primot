-- MODO QUEST (29/12, pedido do dono): um clique e TODAS as naves de todos os PCs ligados largam o que estao fazendo, vao ao templo, entram numa party so
-- e seguem o Knight em fila indiana, curando, potando e batendo nos bichos sem sair da fila. O Knight e dirigido na mao. Clicou de novo: cada um volta ao que fazia.
-- A nave unica, a party e a fila sao as mesmas da aba PARTY (rede.lua e nave.lua). Aqui: quem chama, quem aceita, parar tudo, montar a lista e desfazer.
-- Nenhum PC obedece sem o dono dele ter ACEITADO uma vez, no botao do menu. Quem aceitou sai quando quiser, no mesmo botao.
-- nave/quest.json: { on, id, lider, meu = o lider e deste PC, aceito = nick, visto = ultima noticia do lider, saiu = id, pedido = nick }
local EU = player:getName()
local BASE = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/"
local ARQ = BASE .. "quest.json"
local HORAS, SUMIU = 8 * 3600, 900
local MANDA = { EK = 1, RP = 2, MS = 3, ED = 4 }
local function anota(t) Pala.arquivo("quest.txt", t) end
local function hora() return os.time() end
local Q, texto, lidoEm = {}, nil, -1e9
local function ler(ja)
  if not ja and now - lidoEm < 250 then return Q end
  lidoEm = now
  local ok, s = pcall(function() return g_resources.fileExists(ARQ) and g_resources.readFileContents(ARQ) end)
  if ok and s and s ~= texto then
    local bom, t = pcall(json.decode, s)
    if bom and type(t) == "table" then texto, Q = s, t end
  end
  return Q
end
local function gravar() lidoEm = now pcall(function() texto = json.encode(Q) g_resources.writeFileContents(ARQ, texto) end) end
local function ativa()
  local q = ler()
  if q.on ~= true or type(q.lider) ~= "string" or hora() - (tonumber(q.id) or 0) > HORAS then return end
  if not q.meu and hora() - (tonumber(q.visto) or 0) > SUMIU then return end -- o lider sumiu: ninguem fica preso no templo esperando
  return q
end
function Pala.questAtiva() return ativa() end
function Pala.questConfia(nome) local q = ativa() return q ~= nil and not q.meu and q.lider == nome end -- rede.lua: so o lider da quest manda o plano
function Pala.questTexto()
  local q = ativa()
  if not q then return end
  local G = Pala.naveGrupo()
  if q.lider == EU then return "QUEST: voce lidera" .. (Pala.redeAplicada() and ", " .. #(G.membros or {}) .. " na fila" or ", juntando todos") end
  return Pala.redeAplicada() and "QUEST: na fila do " .. q.lider or "QUEST: indo ao templo"
end
-- o Knight deste PC: o que guarda as boss coins, senao o EK de maior level, senao este char
local function meuLider()
  local ok, c = pcall(function() return json.decode(g_resources.readFileContents(BASE .. "cofre.json")) end)
  if ok and type(c) == "table" and type(c.para) == "string" and (c.para == EU or Pala.meuChar(c.para) and Pala.naveOnline(c.para)) then return c.para end
  local m = { nome = EU, voc = cfg.voc, lvl = lvl() }
  for _, s in ipairs(Pala.meusChars()) do
    local a, b = s.voc == "EK", m.voc == "EK"
    if a and not b or a == b and a and (tonumber(s.lvl) or 0) > m.lvl then m = { nome = s.nome, voc = s.voc, lvl = tonumber(s.lvl) or 0 } end
  end
  return m.nome
end
local function meusNomes() -- "nome:voc" de quem esta no jogo neste PC
  local l = { EU .. ":" .. (cfg.voc or "EK") }
  for _, s in ipairs(Pala.meusChars()) do if s.nome ~= EU and #l < 7 then l[#l + 1] = s.nome .. ":" .. (s.voc or "EK") end end
  table.sort(l)
  return l
end

-- ---------------------------------------------------------------- outros PCs (mensagem privada, tipo Q)
-- lider -> PC: "on;id" (vale tambem como "ainda estou aqui") e "off;id".   PC -> lider: "ok;id;plano;nome:voc,..."  "espera;id" (o dono ainda nao aceitou)  "sai;id"
local PCs, falei = {}, {} -- quem respondeu por aquele PC -> { t, nomes, plano, espera }; nick -> quando chamei
local function dizer(nick, m, ttl) Pala.partyMandar("Q", m, { para = nick, ttl = ttl or 15000, sempre = true, urgente = true }) end
local function nomesDe(s)
  local l = {}
  for x in s:gmatch("[^,]+") do
    local n, v = x:match("^(%a[%a%s'%-%.]*):(%u%u)$")
    if not n or #n > 30 or Pala.meuChar(n) or #l >= 7 then return end
    l[#l + 1] = { nome = n, voc = v }
  end
  return #l > 0 and l or nil
end
local function conheco(nome) return Pala.ehAmigo(nome) or Pala.socorroTem(nome) end
local function encerrar(motivo) -- desliga neste PC
  ler(true)
  if not Q.on then return end
  anota("FIM: " .. motivo)
  Q.on = false
  gravar()
  if Q.meu then Pala.redeDesligar() else Pala.redeSair() end
end
function Pala.questOuvir(nome, s)
  if type(s) ~= "string" or #s > 240 or Pala.meuChar(nome) or not conheco(nome) then return end
  local m, id, resto = s:match("^(%a+);(%d+);?(.*)$")
  if not m then return end
  ler(true)
  if m == "on" then
    if Q.on and Q.meu then return end -- eu ja lidero uma
    if Q.saiu == id then return dizer(nome, "sai;" .. id) end -- quem lidera precisa saber que este PC saiu, e nao que esta mudo
    if hora() - (tonumber(id) or 0) > HORAS then return end
    if Q.aceito ~= nome then
      if Q.pedido ~= nome or Q.pedidoId ~= id then
        Q.pedido, Q.pedidoId = nome, id
        gravar()
        Pala.aviso("MODO QUEST: " .. nome .. " esta chamando todas as naves. Para ir: MENU, NAVE E AMIGOS, ACEITAR.", "ok")
      end
      return dizer(nome, "espera;" .. id)
    end
    if not Q.on or Q.id ~= id then
      Q.on, Q.id, Q.lider, Q.meu, Q.visto = true, id, nome, nil, hora()
      gravar()
      anota("MODO QUEST com " .. nome)
    elseif hora() - (tonumber(Q.visto) or 0) > 20 then Q.visto = hora() gravar() end
    local p = Pala.redePlano()
    return dizer(nome, "ok;" .. id .. ";" .. (p and p.id or 0) .. ";" .. table.concat(meusNomes(), ","))
  elseif m == "off" then
    if Q.on and not Q.meu and Q.lider == nome then encerrar(nome .. " desligou") end
    if Q.pedido == nome then Q.pedido = nil gravar() end
    return
  end
  -- respostas, so para quem lidera
  if not (Q.on and Q.meu and Q.lider == EU and Q.id == id) then return end
  if m == "ok" then
    local plano, l = resto:match("^(%d+);(.+)$")
    local nomes = l and nomesDe(l)
    if not nomes then return end
    for k, x in pairs(PCs) do if k ~= nome then for _, a in ipairs(x.nomes or {}) do if a.nome == nome then PCs[k] = nil break end end end end -- o mesmo PC, por outro char
    if not PCs[nome] then anota(nome .. " vem com " .. #nomes .. " chars") end
    PCs[nome] = { t = now, nomes = nomes, plano = plano }
  elseif m == "espera" then
    if not PCs[nome] then anota(nome .. ": o dono ainda nao aceitou") Pala.aviso("QUEST: falta " .. nome .. " aceitar no MENU do PC dele.") end
    PCs[nome] = { t = now, espera = true }
  elseif m == "sai" then
    if PCs[nome] and PCs[nome].fora then return end
    local todos = { nome } -- o PC inteiro saiu, seja qual for o char que avisou
    for k, x in pairs(PCs) do
      local dele = false
      for _, a in ipairs(x.nomes or {}) do dele = dele or a.nome == nome end
      if dele then todos[#todos + 1] = k for _, a in ipairs(x.nomes) do todos[#todos + 1] = a.nome end end
    end
    for _, n in ipairs(todos) do PCs[n] = { t = now, fora = true } end
    anota(nome .. " saiu")
    Pala.aviso("QUEST: " .. nome .. " saiu.")
  end
end

function Pala.questPlanoFim(nome) ler(true) if Q.on and not Q.meu and Q.lider == nome then encerrar(nome .. " desfez a fila") end end -- segundo aviso do fim: se o "off" se perder, este chega
-- ---------------------------------------------------------------- quem lidera: chama os PCs e monta a fila
local inicio, montouEm, chave = nil, -1e9, nil
local liderei, avisos, avisoEm = nil, 0, -1e9 -- a quest que EU liderei neste client: quem acaba com ela nos outros PCs sou eu, mesmo que voce tenha clicado em outro char
local function lista() -- o lider, os chars deste PC, depois um PC de cada vez. Entre chars do mesmo PC a posicao e exata; entre PCs ela depende de mensagem
  local l, ja = {}, { [EU] = true }
  local function por(n, v, pc) if not ja[n] and #l < 14 then ja[n] = true l[#l + 1] = { nome = n, voc = v, pc = pc } end end
  for _, s in ipairs(Pala.meusChars()) do por(s.nome, s.voc, "") end
  for _, x in pairs(PCs) do if x.nomes and now - x.t < 180000 then for _, a in ipairs(x.nomes) do por(a.nome, a.voc, x.nomes[1].nome) end end end
  table.sort(l, function(a, b)
    if a.pc ~= b.pc then return a.pc < b.pc end
    local x, y = MANDA[a.voc] or 9, MANDA[b.voc] or 9
    if x ~= y then return x < y end
    return a.nome < b.nome
  end)
  local r = { EU }
  for _, a in ipairs(l) do r[#r + 1] = a.nome end
  return r
end
macro(1000, function()
  local q = ativa()
  if not q or not q.meu or q.lider ~= EU then
    inicio = nil
    if liderei and avisos < 3 and now - avisoEm > 9000 then -- repete: uma mensagem perdida deixava o outro PC preso
      avisos, avisoEm = avisos + 1, now
      for _, nick in ipairs(Pala.socorroChamaveis()) do dizer(nick, "off;" .. liderei, 60000) end
    elseif avisos >= 3 then liderei = nil end
    return
  end
  if liderei ~= q.id then liderei, avisos, avisoEm = q.id, 0, -1e9 end
  if not inicio then
    local velho = Pala.redePlano()
    inicio, chave = now, velho and tonumber(velho.id) >= tonumber(q.id) and table.concat(velho.naves[1] or {}, ",") or nil -- recarreguei no meio: a fila continua a mesma
  end
  -- chama: cada PC de 15 em 15 s ate responder e ter o plano certo; depois, de minuto em minuto
  local p = Pala.redePlano()
  local todos, respondeu = 0, 0
  for _, nick in ipairs(Pala.socorroChamaveis()) do
    local r
    for k, x in pairs(PCs) do
      if k == nick then r = x end
      for _, a in ipairs(x.nomes or {}) do if a.nome == nick then r = x nick = k end end
    end
    todos = todos + 1
    if r and (r.nomes or r.fora or r.espera) then respondeu = respondeu + 1 end
    local certo = r and (r.fora or r.nomes and now - r.t < 150000 and (not p or r.plano == p.id))
    if now - (falei[nick] or -1e9) >= (certo and 60000 or 15000) and not (r and r.fora) then
      falei[nick] = now
      dizer(nick, "on;" .. q.id)
      if p and r and r.nomes and r.plano ~= p.id then Pala.redeMandarPara(nick) end
    end
  end
  -- a fila so e montada (ou refeita, quando chega mais gente) com o lider no templo: no meio da quest ninguem muda de lugar
  if not Pala.noTemplo() or hppercent() <= 0 then return end
  local l = lista()
  local k = table.concat(l, ",")
  if k == chave and p then return end
  if #l < 2 or now - inicio < 6000 or respondeu < todos and now - inicio < 25000 or now - montouEm < 12000 then return end
  chave, montouEm = k, now
  anota("fila: " .. k)
  Pala.redeDefinir({ l, {} }, false)
  Pala.aviso("QUEST: " .. #l .. " chars na fila. Espere todos entrarem na party e pode ir.", "ok")
end)

-- ---------------------------------------------------------------- cada char: larga tudo, vai ao templo e, no fim, volta ao que fazia
local pediu = -1e9
local function comecar(q)
  if Pala.revidando() or Pala.pvpAtivo() then return end -- termina a briga primeiro
  local cacava = Pala.cacando() or cfg.querCacar == true or cfg.naveCacava == true or Pala.bossando()
  if Pala.bossando() and not Pala.bossLargar("modo quest") then return end -- no meio de um boss: mata e vem
  if type(cfg.caca) == "table" then cfg.caca.tinha = false Pala.pararCaca("modo quest") if Pala.cacaSemRetorno then Pala.cacaSemRetorno() end end
  if Pala.medindo() then Pala.medirParar("modo quest") end
  if Pala.explorando() then Pala.explorarParar("modo quest") end
  Pala.cofreSegura()
  cfg.questId, cfg.questCacava = q.id, cacava or nil
  cfg.querCacar, cfg.afkVoltar, cfg.naveCacava = false, false, nil
  if Pala.indo() then Pala.cancelarIda() end
  CaveBot.setOff()
  if TargetBot.isOn() then TargetBot.setOff() end
  if Pala.viagem() then Pala.viagemMudar("quest") elseif not Pala.noTemplo() then Pala.voltarTemplo("MODO QUEST", "quest") end
  pediu = now
  anota("larguei tudo: " .. (cacava and "estava cacando" or "estava parado"))
  Pala.aviso("MODO QUEST com " .. q.lider .. ".", "ok")
  saveConfig()
end
local function terminar()
  if Pala.revidando() or Pala.pvpAtivo() then return end
  if not Pala.noTemplo() then -- a nave de antes so volta no templo
    if not Pala.voltando() and now - pediu > 8000 then pediu = now if Pala.indo() then Pala.cancelarIda() end Pala.voltarTemplo("fim da quest", "quest") end
    return
  end
  if Pala.redeAplicada() or Pala.voltando() then return end -- nave.lua ainda esta desfazendo a fila
  local cacava = cfg.questCacava
  cfg.questId, cfg.questCacava = nil, nil
  local e = player:getShield()
  if e >= 3 and e <= 10 and not Pala.naveOn() then g_game.partyLeave() end
  anota("terminei" .. (cacava and ", volto a cacar" or ""))
  if cacava and not Pala.naveMC() then
    cfg.querCacar = true
    if Pala.escolherDeNovo then Pala.escolherDeNovo() end
    if not Pala.cacando() then Pala.iniciarIda("fim da quest") end
  end
  saveConfig()
end
macro(500, function()
  if hppercent() <= 0 or Pala.recarregando then return end
  local q = ativa()
  if not q then
    local a = ler()
    if a.on then encerrar(a.meu and "passou de 8 horas" or "sem noticia do lider") end
    if cfg.questId then terminar() end
    return
  end
  if cfg.questId ~= q.id then return comecar(q) end
  if CaveBot.isOn() and not Pala.voltando() then CaveBot.setOff() end
  if Pala.redeAplicada() and Pala.naveOn() then return end -- na fila: nave.lua cuida
  if not Pala.noTemplo() and not Pala.voltando() and now - pediu > 8000 and not Pala.pvpAtivo() and (q.lider ~= EU or not Pala.redePlano()) then
    pediu = now
    if Pala.indo() then Pala.cancelarIda() end
    Pala.voltarTemplo("MODO QUEST", "quest")
  end
end)

-- ---------------------------------------------------------------- botao
function Pala.questPedido() local q = ler() return not ativa() and q.pedido and q.saiu ~= q.pedidoId and hora() - (tonumber(q.pedidoId) or 0) < HORAS and q.pedido or nil end
function Pala.questRecusar() ler(true) if Q.pedidoId then Q.saiu, Q.pedido = Q.pedidoId, nil gravar() anota("agora nao") end end
-- para o lider: quem falta, em palavras
function Pala.questFalta()
  local q = ativa()
  if not q or q.lider ~= EU then return end
  local aceitar, mudo, vem, saiu = {}, {}, 0, {}
  for _, nick in ipairs(Pala.socorroChamaveis()) do
    local r = PCs[nick]
    for _, x in pairs(PCs) do for _, a in ipairs(x.nomes or {}) do if a.nome == nick then r = x end end end
    if r and r.fora then saiu[#saiu + 1] = nick elseif r and r.espera then aceitar[#aceitar + 1] = nick elseif r and r.nomes and now - r.t < 180000 then vem = vem + #r.nomes else mudo[#mudo + 1] = nick end
  end
  return aceitar, mudo, vem, saiu
end
function Pala.questBotao()
  if ativa() then return "SAIR DO MODO QUEST" end
  local p = Pala.questPedido()
  return p and "ACEITAR QUEST DE " .. p:upper():sub(1, 12) or "MODO QUEST: CHAMAR TODOS"
end
function Pala.questClique()
  local q = ativa()
  ler(true)
  if q then
    if q.meu then
      encerrar("voce desligou")
      return Pala.aviso("QUEST: acabou. Cada um volta ao que estava fazendo.", "ok")
    end
    Q.saiu = q.id
    dizer(q.lider, "sai;" .. q.id, 40000)
    encerrar("voce saiu")
    return Pala.aviso("QUEST: os chars deste PC sairam.", "ok")
  end
  local p = Pala.questPedido()
  if p then
    Q.aceito, Q.pedido, Q.on, Q.id, Q.lider, Q.meu, Q.visto, Q.saiu = p, nil, true, Q.pedidoId, p, nil, hora(), nil
    gravar()
    anota("aceitei o modo quest de " .. p)
    Pala.aviso("QUEST: aceito. Das proximas vezes os chars deste PC vao sozinhos.", "ok")
    return dizer(p, "ok;" .. Q.id .. ";0;" .. table.concat(meusNomes(), ","))
  end
  local l = meuLider()
  Q.on, Q.id, Q.lider, Q.meu, Q.visto = true, tostring(hora()), l, true, nil
  gravar()
  PCs, falei, inicio = {}, {}, nil
  anota("CHAMEI TODOS. Lider: " .. l)
  Pala.aviso("MODO QUEST: todas as naves vao ao templo. " .. (l == EU and "Voce lidera com este char." or "O lider e o " .. l .. "."), "ok")
end
