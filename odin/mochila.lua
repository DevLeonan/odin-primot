-- MOCHILA: abre a backpack ao entrar no jogo (tambem depois de cair, morrer ou religar o bot)
Pala.usarAba("Util")
Pala.titulo("Mochila")
Pala.switch("abrirBp", "Abrir BP ao logar", "Necessario para contar potions, repor municao e proteger itens do !sellall")
Pala.switch("abrirDentro", "Abrir BPs de dentro", "Abre tambem ate 4 backpacks que estiverem dentro da principal")

local tentativas, principal, abertas = 0, false, 0
macro(1000, function()
  if not cfg.abrirBp or hppercent() <= 0 or tentativas > 30 then return end
  if not principal then
    if Pala.temBackpackAberta() then principal = true return end
    tentativas = tentativas + 1
    if getBack() then g_game.open(getBack()) end
    return
  end
  if not cfg.abrirDentro or abertas >= 4 then return end
  -- uma por segundo, para o servidor aceitar todas
  local n = 0
  for _, container in pairs(getContainers()) do
    for _, item in ipairs(container:getItems()) do
      if item:isContainer() then
        n = n + 1
        if n > abertas then
          abertas = n
          return g_game.open(item, nil)
        end
      end
    end
    break -- so olha dentro da principal
  end
  abertas = 4
end)
