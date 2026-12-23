/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.data_quality.domain.types.ids.validationrule;

import uim.platform.data_quality;
import uim.foundation.core.datatypes.identifiers.typed : StringId;

mixin(ShowModule!());

@safe:

alias ValidationRuleId = StringId!"ValidationRule";
mixin(stringIdFunctions("ValidationRuleId"));
///
unittest {
    mixin(testStringId("ValidationRuleId"));
}