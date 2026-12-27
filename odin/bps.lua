-- BPS: um motor so para tudo que depende de item dentro de mochila (stamina, loot de boss, faxina, abrir ao logar).
-- O client so enxerga o que esta em BP ABERTA. Com a principal cheia, o servidor poe o item na de dentro, fechada, e o bot achava que ele nao existia.
-- Cuidado principal: mandar "abrir" uma BP que ja esta aberta FECHA ela. Aqui, se uma janela some depois do meu clique, eu abro de novo na hora.
local MAX_JANELAS = 14 -- o client aguenta 16
local M -- busca de agora: { nome, uso, t, pilha = { { w = janela, i = ultimo olhado } }, abri = { [janela] = true }, espera, falta, livre }
local saindo = { t = -1e9 } -- janelas que mandei fechar no fim da ultima busca
local geracao = {} -- quantas vezes cada numero de janela ja foi reaproveitado

local function ehMinha(c) local it = c:getContainerItem() return it and it:isPickupable() or false end -- corpo, bau e depot nao contam
function Pala.bpsAbertas()
  local l = {}
  for id, c in pairs(getContainers()) do if ehMinha(c) then l[#l + 1] = { id = id, c = c } end end
  table.sort(l, function(a, b) return a.id < b.id end)
  return l
end
local function porId(id) for i, c in pairs(getContainers()) do if i == id and ehMinha(c) then return c end end end
local function janelas() local l, n = {}, 0 for id, c in pairs(getContainers()) do l[id] = ehMinha(c) n = n + 1 end return l, n end
local function ehBp(x) return x:isContainer() and x:isPickupable() end
-- parece tudo aberto: cada BP de dentro que aparece tem a sua janela. E so um atalho (op.rapido), nunca prova: quem vai gastar gold abre uma por uma
local function principalAberta() -- clicar numa BP dentro da principal troca a janela: so a de dentro fica aberta
  local b = getBack()
  for _, w in ipairs(Pala.bpsAbertas()) do if not w.c:hasParent() and b and w.c:getContainerItem():getId() == b:getId() then return true end end
  return false
end
function Pala.bpsTudoAberto()
  local l, dentro, filhas = Pala.bpsAbertas(), 0, 0
  if not principalAberta() then return false end
  for _, b in ipairs(l) do
    if b.c:hasParent() then filhas = filhas + 1 end
    for _, x in ipairs(b.c:getItems()) do if ehBp(x) then dentro = dentro + 1 end end
  end
  return dentro <= filhas
end
-- Recolher so o que esta expandido: recolher duas vezes seguidas estraga a altura guardada e a BP nao abriria mais direito com um clique
function Pala.bpsRecolher(c)
  local w = c and c.window
  if not w then return end
  local ok, on = pcall(function() return w:isOn() end)
  if not (ok and on) then pcall(function() w:minimize() end) end
end
function Pala.temBackpackAberta() return #Pala.bpsAbertas() > 0 end -- a janela de um corpo nao conta
function Pala.bpsLivre() return M and M.livre or 0 end -- lugares vazios na ultima busca completa
function Pala.bpsGeracao(id) return geracao[id] or 0 end
local function fechar(id)
  local c = porId(id)
  if c then g_game.close(c) end
  return c ~= nil
end
function Pala.bpsOcupado(nome) return M ~= nil and (M.acabando or M.nome ~= nome and now - M.uso < 4000) or false end

local function abrir(x, dados)
  local antes, n = janelas()
  if n >= MAX_JANELAS + 1 then M.falta = "janelas demais" return false end
  M.espera = { antes = antes, t = now, x = x, vez = (dados and dados.vez or 0) + 1, dono = dados and dados.dono, i = dados and dados.i, raiz = dados and dados.raiz }
  g_game.open(x, nil)
  return true
end
local function relerItem(e) -- o item de novo, pelo lugar: o objeto velho pode nao valer mais
  if e.raiz then return getBack() end
  local c = porId(e.dono)
  local p = c and e.x and e.x:getPosition()
  local x = c and (p and p.x == 65535 and p.y == 64 + e.dono and c:getItems()[p.z + 1] or c:getItems()[e.i])
  return x and ehBp(x) and x or nil
end
local function fechandoJa(id) if now - saindo.t < 3000 then for i, x in ipairs(saindo) do if x == id then return i end end end end -- esta sumindo porque EU mandei
local function esperar() -- true: ainda esperando a resposta do servidor
  local e, agora = M.espera, (janelas())
  local novo, sumiu
  for id in pairs(agora) do if e.antes[id] == nil and porId(id) then novo = id end end
  for id, minha in pairs(e.antes) do if minha and agora[id] == nil and not fechandoJa(id) then sumiu = id end end -- o corpo que fechou nao conta
  if novo then
    geracao[novo], M.espera = (geracao[novo] or 0) + 1, nil
    local k = fechandoJa(novo)
    if k then table.remove(saindo, k) end
    -- ela ja estava aberta: ou o clique fechou e eu reabri (e.sumiu), ou o servidor so trocou o numero da janela (sumiu e apareceu juntos).
    -- E a mesma BP com outro numero: continua a valer o que ja olhei dela
    local velha, tinha = e.sumiu or sumiu, false
    if velha then for _, f in ipairs(M.pilha) do if f.w == velha then f.w, tinha = novo, true end end end
    if velha and M.abri[velha] then M.abri[velha], M.abri[novo] = nil, true end
    if not velha and not e.raiz then M.abri[novo] = true end
    if not tinha and not e.sumiu then M.pilha[#M.pilha + 1] = { w = novo, i = 0 } end
    return true -- uma volta para quem pediu olhar o que tem dentro
  end
  if sumiu and not e.sumiu then
    local x = relerItem(e)
    if not x then M.falta, M.espera = "a BP mudou de lugar", nil return false end
    e.sumiu, e.antes, e.t = sumiu, agora, now
    g_game.open(x, nil)
    return true
  end
  if now - e.t < 1300 then return true end
  local x = relerItem(e)
  if x and e.vez < 3 then
    local s = e.sumiu
    abrir(x, e)
    if M.espera then M.espera.sumiu = s end
    return true
  end
  M.falta, M.espera = "o servidor nao abriu uma BP", nil
  return false
end

function Pala.bpsFim(nome) -- fecha so o que EU abri
  if not M or nome and M.nome ~= nome then return end
  if M.espera then M.acabando = true return end -- tem um clique no ar: espera a resposta, senao sobra janela aberta (ou a sua fica fechada)
  saindo = { t = now }
  for id in pairs(M.abri) do
    if not M.manter then fechar(id) saindo[#saindo + 1] = id
    else Pala.bpsRecolher(porId(id)) end -- aberta, mas recolhida: nao enche a tela
  end
  M = nil
end
macro(200, function()
  if not M then return end
  if M.acabando and not (M.espera and esperar()) or not M.acabando and now - M.uso > 6000 then Pala.bpsFim() end -- a segunda: quem pediu desistiu no meio
end)

-- Chamar em toda volta do macro. olhar(c, id): achou nesta janela? (qualquer valor verdadeiro)
-- "procurando" | "achei", valor, janela | "nao tem" (abri e olhei TODAS) | "incompleto" (alguma nao abriu: nao da para afirmar que nao tem)
-- op.manter = n: deixa abertas ate n janelas no fim. op.rapido: nao mexe se ja parece estar tudo aberto
function Pala.bpsBusca(nome, olhar, op)
  if M and (M.acabando or M.nome ~= nome) then
    if not Pala.bpsOcupado(nome) then Pala.bpsFim() end
    if M then return "procurando" end
  end
  if not M and now - saindo.t < 1200 then -- a ultima busca ainda esta fechando as dela: comecar agora confundiria as duas
    for _, id in ipairs(saindo) do if porId(id) then return "procurando" end end
  end
  if not M then
    M = { nome = nome, uso = now, t = now, pilha = {}, abri = {}, livre = 0, manter = op and op.manter }
    local l = Pala.bpsAbertas()
    for i = #l, 1, -1 do M.pilha[#M.pilha + 1] = { w = l[i].id, i = 0 } end
    M.tudo = op and op.rapido and Pala.bpsTudoAberto() or false
  end
  M.uso = now
  local esperando = M.espera and esperar() -- antes de olhar: a janela nova ja fica anotada como minha, para fechar no fim
  for _, b in ipairs(Pala.bpsAbertas()) do
    local r = olhar and olhar(b.c, b.id)
    if r then return "achei", r, b.id end
  end
  if M.fim then return M.fim end
  if now - M.t > 60000 then M.falta, M.fim = "demorou", "incompleto" return M.fim end
  if M.fechando then -- espera a janela sumir mesmo, para nao confundir com uma que o clique fechou
    if porId(M.fechando.id) and now - M.fechando.t < 900 then return "procurando" end
    M.fechando = nil
  end
  if esperando then return "procurando" end
  while true do
    local f = M.pilha[#M.pilha]
    if not f then
      if not M.raiz and not principalAberta() then -- nenhuma aberta: comeca pela principal
        M.raiz = true
        local b = getBack()
        if not b or not b:isContainer() then M.falta = "sem mochila" elseif abrir(b, { raiz = true }) then return "procurando" end
      end
      M.fim = M.falta and "incompleto" or "nao tem"
      return M.fim
    end
    local c = porId(f.w)
    if not c then M.falta = M.falta or "uma BP fechou no meio" table.remove(M.pilha)
    else
      local itens = c:getItems()
      if f.n and #itens ~= f.n then -- entrou ou saiu item no meio: os lugares andaram. Recomeca esta BP
        f.vezes = (f.vezes or 0) + 1
        if f.vezes > 3 then M.falta = "itens mudando de lugar" elseif not M.tudo then f.i = 0 end
      end
      f.n = #itens
      local x, i
      if not M.tudo then for k = f.i + 1, #itens do if ehBp(itens[k]) then x, i = itens[k], k break end end end
      if x then
        f.i = i
        if abrir(x, { dono = f.w, i = i }) then return "procurando" end
      else
        M.livre = M.livre + math.max(0, c:getCapacity() - #itens)
        table.remove(M.pilha)
        local _, n = janelas()
        if M.abri[f.w] and not (M.manter and n <= M.manter) then
          M.abri[f.w] = nil
          fechar(f.w)
          M.fechando = { id = f.w, t = now }
          return "procurando"
        end
      end
    end
  end
end
function Pala.bpsSegurar(nome) if M and M.nome == nome then M.uso = now end end -- ainda mexendo na janela aberta: nao feche
function Pala.bpsMotivo() return M and M.falta or nil end
