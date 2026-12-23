/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.masterdata_governance.domain.types.dataqualityscore;

import uim.platform.masterdata_governance;
import uim.foundation.core.datatypes.identifiers.typed : StringId;

mixin(ShowModule!());

@safe:
alias DataQualityScoreId = StringId!"DataQualityScore";
mixin(stringIdFunctions("DataQualityScoreId"));
///
unittest {
    mixin(testStringId("DataQualityScoreId"));
}