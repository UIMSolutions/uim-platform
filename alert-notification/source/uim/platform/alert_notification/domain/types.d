/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.alert_notification.domain.types;

import uim.platform.alert_notification;
import uim.foundation.core.datatypes.identifiers.typed : StringId;

mixin(ShowModule!());

@safe:

alias ConditionId = StringId!"Condition";
alias ActionId = StringId!"Action";
alias SubscriptionId = StringId!"Subscription";
alias AlertEventId = StringId!"AlertEvent";
alias MatchedEventId = StringId!"MatchedEvent";
alias UndeliveredEventId = StringId!"UndeliveredEvent";
