-- MOCHILA: abre a backpack ao entrar no jogo (tambem depois de cair, morrer ou religar o bot)
Pala.usarAba("Util")
Pala.titulo("Mochila")
if not cfg.bpsV1 then cfg.bpsV1, cfg.abrirDentro = true, true end -- com a principal cheia, stamina e loot caem nas de dentro
if not cfg.bpsV2 then cfg.bpsV2, cfg.abrirBp, cfg.abrirDentro, cfg.bpsMin = true, true, true, true end -- regra do dono: todas abertas e todas recolhidas, em todos os PCs
Pala.switch("abrirBp", "Abrir BP ao logar", "Necessario para contar potions, repor municao e proteger itens do !sellall")
Pala.switch("abrirDentro", "Abrir BPs de dentro", "Abre tambem todas as backpacks de dentro (ate 12) e deixa recolhidas. Com BP fechada o bot nao ve o que caiu nela")

Pala.switch("bpsMin", "Minimizar BPs", "Toda BP aberta fica minimizada. Se voce expandir uma para mexer nela, ela recolhe sozinha depois de 1 minuto")

local pronto, comecou, abriEm = false, now, -1e9

-- SEMPRE RECOLHIDAS: a janela nova recolhe na hora, a principal tambem. Corpo e depot nao contam
local vista = {}
macro(150, function()
  if not cfg.bpsMin then vista = {} return end
  local agora = {}
  for _, b in ipairs(Pala.bpsAbertas()) do
    local w = b.c.window
    if w then
      local v = vista[b.id]
      if not v or v.w ~= w then
        Pala.bpsRecolher(b.c)
        v = { w = w }
      else
        local ok, on = pcall(function() return w:isOn() end)
        if ok and not on then
          v.t = v.t or now
          if now - v.t > 60000 then v.t = nil Pala.bpsRecolher(b.c) end
        else v.t = nil end
      end
      agora[b.id] = v
    end
  end
  vista = agora
end)

-- SEMPRE ABERTAS: fechou alguma (morte, clique, BP trocada de lugar) ou ganhou BP nova: abre de novo
local ficaram, conferir, pausa = 0, now + 30000, 60000
macro(1000, function()
  if not pronto or not cfg.abrirBp or hppercent() <= 0 or not getBack() then return end
  local n = #Pala.bpsAbertas()
  if n == 0 then pronto, comecou = false, now - 1000 return end -- sem nenhuma o bot fica cego: abre ja, ate na briga
  if now < conferir or not cfg.abrirDentro or Pala.emPvp or Pala.revidando() or Pala.cacaAtiva() or Pala.bossando() or Pala.bpsOcupado("conferir") then return end
  for _, c in pairs(getContainers()) do local it = c:getContainerItem() if it and not it:isPickupable() then conferir = now + 15000 return end end -- pegando loot de um corpo: nao atrapalha
  conferir = now + pausa
  if n >= 12 or Pala.bpsTudoAberto() then pausa = 60000 return end
  pausa = n == ficaram and 600000 or 60000 -- da outra vez tambem parou aqui: insiste de 10 em 10 min
  pronto = false
end)
macro(300, function()
  if pronto or not cfg.abrirBp or hppercent() <= 0 or now - comecou < 1500 then return end
  if Pala.bpsOcupado("abrir") then return end
  if Pala.emPvp or Pala.revidando() then -- brigando: so a principal, sem ela o bot nao ve MW, SD nem potion. As de dentro, depois da briga
    if not Pala.temBackpackAberta() and getBack() and now - abriEm > 1500 then abriEm = now g_game.open(getBack()) end
    return
  end
  if not getBack() then pronto = now - comecou > 40000 return end
  if not cfg.abrirDentro and Pala.temBackpackAberta() then pronto = true return end
  local r = Pala.bpsBusca("abrir", cfg.abrirDentro and function() return false end or function() return true end, { manter = 12, rapido = true })
  if r ~= "procurando" then
    pronto, ficaram = true, #Pala.bpsAbertas()
    Pala.arquivo("piloto.txt", "BPs: " .. #Pala.bpsAbertas() .. " abertas, " .. Pala.bpsLivre() .. " lugares livres" .. (Pala.bpsMotivo() and " (" .. Pala.bpsMotivo() .. ")" or ""))
    Pala.bpsFim("abrir")
  end
end)
