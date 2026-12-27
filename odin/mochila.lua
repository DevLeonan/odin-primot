-- MOCHILA: abre a backpack ao entrar no jogo (tambem depois de cair, morrer ou religar o bot)
Pala.usarAba("Util")
Pala.titulo("Mochila")
if not cfg.bpsV1 then cfg.bpsV1, cfg.abrirDentro = true, true end -- com a principal cheia, stamina e loot caem nas de dentro
Pala.switch("abrirBp", "Abrir BP ao logar", "Necessario para contar potions, repor municao e proteger itens do !sellall")
Pala.switch("abrirDentro", "Abrir BPs de dentro", "Abre tambem todas as backpacks de dentro (ate 12) e deixa recolhidas. Com BP fechada o bot nao ve o que caiu nela")

local pronto, comecou, abriEm = false, now, -1e9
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
    pronto = true
    Pala.arquivo("piloto.txt", "BPs: " .. #Pala.bpsAbertas() .. " abertas, " .. Pala.bpsLivre() .. " lugares livres" .. (Pala.bpsMotivo() and " (" .. Pala.bpsMotivo() .. ")" or ""))
    Pala.bpsFim("abrir")
  end
end)
