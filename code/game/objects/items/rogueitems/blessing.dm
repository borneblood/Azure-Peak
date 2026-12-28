/obj/item/proc/is_bless_officiant(mob/living/user)
	return bless_office && user.mind?.assigned_role == bless_office

/obj/item/proc/is_of_bless_faith(mob/living/user)
	var/mob/living/carbon/human/H = user
	if(!istype(H))
		return FALSE
	switch(bless_faith)
		if(BLESS_FAITH_TENNITE)
			return (H.patron?.type in ALL_DIVINE_PATRONS)
		if(BLESS_FAITH_PSYDON)
			return (H.patron?.type in OLD_GOD_PATRON)
		if(BLESS_FAITH_ASCENDANT)
			return (H.patron?.type in ALL_INHUMEN_PATRONS)
	return FALSE

/obj/item/proc/has_bless_skill(mob/living/user)
	return user.get_skill_level(/datum/skill/magic/holy) >= SKILL_LEVEL_EXPERT

/// Whether the blessing carries power: the office holder, or an Expert of the matching faith.
/obj/item/proc/can_bless(mob/living/user)
	if(is_bless_officiant(user))
		return TRUE
	return has_bless_skill(user) && is_of_bless_faith(user)

/// Only office holders may bless arms.
/obj/item/proc/can_bless_arms(mob/living/user)
	return is_bless_officiant(user)

/// Item-specific requirements (literacy, being lit, etc).
/obj/item/proc/bless_ready(mob/living/user)
	return TRUE

/obj/item/proc/bless_refusal(mob/living/user)
	to_chat(user, span_warning("I lack the authority to bless with \the [src]."))

/// The single entry point for blessing.
/obj/item/proc/perform_bless(atom/target, mob/living/user)
	if(!bless_faith || (!isliving(target) && !isitem(target)))
		return FALSE
	if(!bless_ready(user))
		return FALSE
	var/authorized = can_bless(user)
	if(!authorized && !has_bless_skill(user))
		bless_refusal(user)
		return FALSE
	// Skill without authority still performs the rite, to no effect.
	if(!authorized || (isitem(target) && !can_bless_arms(user)))
		return bless_cosmetic(target, user)
	if(isliving(target))
		return bless_living(target, user)
	return bless_item(target, user)

/// Looks like the real thing, but grants no mood, buff or silver blessing.
/obj/item/proc/bless_cosmetic(atom/target, mob/living/user)
	playsound(user, 'sound/magic/censercharging.ogg', 100)
	user.visible_message(span_info("[user] holds \the [src] over \the [target][isliving(target) ? ", offering a solemn blessing" : ""]..."))
	if(!do_after(user, 5 SECONDS, target = target))
		return FALSE
	new /obj/effect/temp_visual/bless(get_turf(target))
	if(isliving(target))
		playsound(target, 'sound/magic/bless.ogg', 100, FALSE)
		user.visible_message(span_blue("[user] blesses [target]."))
	to_chat(user, span_notice("I perform the rite, but it carries no power."))
	return TRUE

/// Mood events left on someone who received this faith's blessing as an outsider.
/obj/item/proc/get_outsider_marks(faith)
	switch(faith)
		if(BLESS_FAITH_TENNITE)
			return list(/datum/stressevent/blessed_neutral, /datum/stressevent/blessed_evil)
		if(BLESS_FAITH_PSYDON)
			return list(/datum/stressevent/psycenser_neutral, /datum/stressevent/psycenser_evil)
		if(BLESS_FAITH_ASCENDANT)
			return list(/datum/stressevent/blessed_temptation, /datum/stressevent/blessed_heresy)

/// Mood event left on someone who received their own faith's blessing.
/obj/item/proc/get_favoured_mark(faith)
	switch(faith)
		if(BLESS_FAITH_TENNITE)
			return /datum/stressevent/blessed
		if(BLESS_FAITH_PSYDON)
			return /datum/stressevent/psycenser
		if(BLESS_FAITH_ASCENDANT)
			return /datum/stressevent/blessed_ascendant

/// Whether the target carries any trace of this faith's blessing.
/obj/item/proc/has_blessing_of(mob/living/target, faith)
	if(faith == BLESS_FAITH_PSYDON && target.has_status_effect(/datum/status_effect/buff/censerbuff))
		return TRUE
	if(target.has_stress_event(get_favoured_mark(faith)))
		return TRUE
	for(var/mark in get_outsider_marks(faith))
		if(target.has_stress_event(mark))
			return TRUE
	return FALSE

/// Whether the target still holds a blessing from this same faith. Other faiths can be overwritten.
/obj/item/proc/is_already_blessed(mob/living/target)
	for(var/mark in get_outsider_marks(bless_faith))
		if(target.has_stress_event(mark))
			return TRUE
	if(bless_faith == BLESS_FAITH_PSYDON)
		return !!target.has_status_effect(/datum/status_effect/buff/censerbuff)
	// The mood outlasts the buff, so both are needed to refuse.
	return target.has_status_effect(/datum/status_effect/buff/blessed) && target.has_stress_event(get_favoured_mark(bless_faith))

/obj/item/proc/clear_blessings(mob/living/target)
	target.remove_status_effect(/datum/status_effect/buff/blessed)
	target.remove_status_effect(/datum/status_effect/buff/censerbuff)
	for(var/faith in list(BLESS_FAITH_TENNITE, BLESS_FAITH_PSYDON, BLESS_FAITH_ASCENDANT))
		target.remove_stress(get_favoured_mark(faith))
		for(var/mark in get_outsider_marks(faith))
			target.remove_stress(mark)

/// Replaces any blessing from another faith. Returns TRUE if tearing it out should hurt.
/obj/item/proc/overwrite_blessings(mob/living/target)
	var/painful = FALSE
	// Psydon's blessing gives way without a fight.
	for(var/faith in list(BLESS_FAITH_TENNITE, BLESS_FAITH_ASCENDANT))
		if(faith != bless_faith && has_blessing_of(target, faith))
			painful = TRUE
	clear_blessings(target)
	return painful

/obj/item/proc/bless_pain(mob/living/target)
	target.emote("painscream", forced = TRUE)
	target.visible_message(span_danger("[target] contorts in pain as the blessing settles!"), \
		span_userdanger("A sharp pain courses through my head! I contort in agony as the blessing settles!"))

/obj/item/proc/bless_living(mob/living/target, mob/living/user)
	if(is_already_blessed(target))
		to_chat(user, span_warning("[target] has already been blessed."))
		return FALSE

	playsound(user, 'sound/magic/censercharging.ogg', 100)
	user.visible_message(span_info("[user] holds \the [src] over \the [target], offering a solemn blessing..."))
	if(!do_after(user, 5 SECONDS, target = target))
		return FALSE
	if(is_already_blessed(target)) // someone else may have finished first
		return FALSE

	var/mob/living/carbon/human/H = target
	// Animals and others without a patron only get the visual.
	if(istype(H) && H.patron)
		var/painful = overwrite_blessings(H)
		if(is_of_bless_faith(H))
			apply_favoured_blessing(H)
		else
			apply_unwanted_blessing(H)
		if(painful)
			bless_pain(H)

	playsound(target, 'sound/magic/bless.ogg', 100, FALSE)
	new /obj/effect/temp_visual/bless(get_turf(target))
	user.visible_message(span_blue("[user] blesses [target]."))
	return TRUE

/// Blessing received by a follower of the same faith.
/obj/item/proc/apply_favoured_blessing(mob/living/target)
	switch(bless_faith)
		if(BLESS_FAITH_TENNITE)
			to_chat(target, span_hypnophrase("You feel the Ten's blessings settle upon your soul."))
			target.apply_status_effect(/datum/status_effect/buff/blessed)
			target.add_stress(/datum/stressevent/blessed)
		if(BLESS_FAITH_PSYDON)
			to_chat(target, span_hypnophrase("The fragrance of SYON's shard invigorates you!"))
			target.apply_status_effect(/datum/status_effect/buff/censerbuff)
			target.add_stress(/datum/stressevent/psycenser)
		if(BLESS_FAITH_ASCENDANT)
			to_chat(target, span_hypnophrase("You feel the Ascendants' favour settle upon your soul."))
			target.apply_status_effect(/datum/status_effect/buff/blessed)
			target.add_stress(/datum/stressevent/blessed_ascendant)

/// Blessing received by a follower of another faith. Each pairing has its own reaction.
/obj/item/proc/apply_unwanted_blessing(mob/living/carbon/human/target)
	var/patron_type = target.patron?.type
	switch(bless_faith)
		if(BLESS_FAITH_TENNITE)
			if(patron_type in OLD_GOD_PATRON) // reluctant, but accepting
				to_chat(target, span_hypnophrase("You feel the Ten's blessings reluctantly settle upon your soul."))
				target.add_stress(/datum/stressevent/blessed_neutral)
			else if(patron_type in ALL_INHUMEN_PATRONS) // judgement
				to_chat(target, span_boldred("You feel the Ten's blessings weigh upon your soul."))
				target.add_stress(/datum/stressevent/blessed_evil)
		if(BLESS_FAITH_PSYDON) // coaxing them back
			if(patron_type in ALL_DIVINE_PATRONS)
				to_chat(target, span_hypnophrase("The fragrance of SYON's shard comforts you, providing a moment of clarity..."))
				target.add_stress(/datum/stressevent/psycenser_neutral)
			else if(patron_type in ALL_INHUMEN_PATRONS)
				to_chat(target, span_hypnophrase("The fragrance of SYON's shard provokes a moment of clarity..."))
				target.add_stress(/datum/stressevent/psycenser_evil)
		if(BLESS_FAITH_ASCENDANT)
			if(patron_type in ALL_DIVINE_PATRONS) // temptation
				to_chat(target, span_hypnophrase("Something offers you more than your gods ever have..."))
				target.add_stress(/datum/stressevent/blessed_temptation)
			else if(patron_type in OLD_GOD_PATRON) // pure heresy
				to_chat(target, span_boldred("You feel as if dark tendrils are trying to enwrap your very soul...!"))
				target.add_stress(/datum/stressevent/blessed_heresy)

/obj/item/proc/bless_item(obj/item/target, mob/living/user)
	if(istype(target, /obj/item/rogueweapon/huntingknife/idagger/steel/profane))
		if(!is_bless_officiant(user))
			to_chat(user, span_warning("I lack the authority to free the souls within this dagger."))
			return FALSE
		var/obj/item/rogueweapon/huntingknife/idagger/steel/profane/zevil_dagger = target
		zevil_dagger.attempt_to_break(zevil_dagger, user, bless_faith == BLESS_FAITH_PSYDON ? 2 : 1)
		return TRUE

	if(!can_bless_arms(user))
		to_chat(user, span_warning("I may bless souls, but not arms."))
		return FALSE

	var/datum/component/silverbless/CP = target.GetComponent(/datum/component/silverbless)
	if(!CP)
		to_chat(user, span_info("\The [target] cannot be blessed."))
		return FALSE
	if(CP.is_blessed)
		to_chat(user, span_info("It has already been blessed."))
		return FALSE

	var/psydonic = (bless_faith == BLESS_FAITH_PSYDON)
	if(!(CP.silver_type & (psydonic ? SILVER_PSYDONIAN : SILVER_TENNITE)))
		to_chat(user, span_info("\The [target] cannot receive this blessing."))
		return FALSE

	playsound(user, 'sound/magic/censercharging.ogg', 100)
	user.visible_message(span_info("[user] holds \the [src] over \the [target]..."))
	if(!do_after(user, 5 SECONDS, target = target))
		return FALSE
	CP.try_bless(psydonic ? BLESSING_PSYDONIAN : BLESSING_TENNITE)
	new /obj/effect/temp_visual/bless(get_turf(target))
	return TRUE

// Uses an existing icon so it compiles. Swap these for your own DMI.
/obj/effect/temp_visual/bless
	icon = 'icons/effects/effects.dmi'
	icon_state = "extinguish"
	duration = 8
