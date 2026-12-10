function AiPokeRun takes nothing returns nothing
if AiPokeCaster!=null and AiPokeTarget!=null and AiHarassCastByHeroType(AiPokeCaster,AiPokeTarget)then
call AiExpHit(9,GetPlayerId(GetOwningPlayer(AiPokeCaster)))
endif
endfunction
