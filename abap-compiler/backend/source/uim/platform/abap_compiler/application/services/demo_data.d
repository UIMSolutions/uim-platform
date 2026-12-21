/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: five programs of different types — one with
/// errors, one with obsolete statements — each compiled once.
module uim.platform.abap_compiler.application.services.demo_data;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

enum string demoHelloWorld = `REPORT zuim_hello_world.

* Classic list output
PARAMETERS p_name TYPE string DEFAULT 'World'.

START-OF-SELECTION.
  DATA(lv_greeting) = |Hello { p_name }!|.
  WRITE: / lv_greeting,
         / 'Compiled by the UIM ABAP compiler'.
`;

enum string demoFlightReport = `REPORT zuim_flight_report.

TYPES: BEGIN OF ty_flight,
         carrid TYPE c LENGTH 3,
         connid TYPE n LENGTH 4,
         seats  TYPE i,
       END OF ty_flight.

DATA lt_flights TYPE STANDARD TABLE OF ty_flight WITH EMPTY KEY.

START-OF-SELECTION.
  SELECT carrid, connid, seatsmax AS seats
    FROM sflight
    INTO TABLE @lt_flights
    UP TO 20 ROWS.

  LOOP AT lt_flights INTO DATA(ls_flight).
    IF ls_flight-seats > 200.
      WRITE: / ls_flight-carrid, ls_flight-connid, 'large aircraft'.
    ELSEIF ls_flight-seats > 100.
      WRITE: / ls_flight-carrid, ls_flight-connid, 'medium aircraft'.
    ELSE.
      WRITE: / ls_flight-carrid, ls_flight-connid, 'small aircraft'.
    ENDIF.
  ENDLOOP.
`;

enum string demoCalculator = `CLASS zcl_uim_calculator DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS add
      IMPORTING iv_a TYPE i iv_b TYPE i
      RETURNING VALUE(rv_sum) TYPE i.
    METHODS divide
      IMPORTING iv_a TYPE i iv_b TYPE i
      RETURNING VALUE(rv_result) TYPE decfloat34
      RAISING cx_sy_zerodivide.
ENDCLASS.

CLASS zcl_uim_calculator IMPLEMENTATION.
  METHOD add.
    rv_sum = iv_a + iv_b.
  ENDMETHOD.

  METHOD divide.
    IF iv_b = 0.
      RAISE EXCEPTION TYPE cx_sy_zerodivide.
    ENDIF.
    rv_result = iv_a / iv_b.
  ENDMETHOD.
ENDCLASS.
`;

enum string demoLegacy = `REPORT zuim_legacy_totals.

TABLES sflight.
DATA: lv_total TYPE i,
      lv_count TYPE i.

SELECT * FROM sflight.
  ADD sflight-seatsocc TO lv_total.
  ADD 1 TO lv_count.
ENDSELECT.

MOVE lv_total TO lv_count.
PERFORM print_totals.

FORM print_totals.
  WRITE: / 'Total seats:', lv_total.
ENDFORM.
`;

enum string demoBroken = `REPORT zuim_broken_demo.

DATA lv_counter TYPE i.
DATA lv_counter TYPE string.

DO 10 TIMES.
  lv_counter = lv_counter + 1.
  IF lv_counter > 5.
    WRITE 'more than five.
  ENDIF.

WRITE / 'done'.
`;

SeedResult seedDemoData(AbapPorts ports, TenantId t, UserId actor, long now = 0) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.programs.list(t, system).length > 0)
    throw AbapException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto developer = Caller.system("dana.developer");

  void program(string id, string name, string title, string type, string language, string packageName, string source) {
    ports.programs.create(createCommand(t, developer, id, ProgramInput(name, title, type, language, packageName, source)));
    r.programs++;
    CompileRequest c;
    c.tenantId = t;
    c.caller = developer;
    c.programId = id;
    ports.compiler.compile(c);
    r.jobs++;
  }

  program("hello-world", "ZUIM_HELLO_WORLD", "Hello World with a selection screen", "report", "EN", "$TMP", demoHelloWorld);
  program("flight-report", "ZUIM_FLIGHT_REPORT", "Flights by aircraft size", "report", "EN", "ZUIM_DEMO", demoFlightReport);
  program("calculator", "ZCL_UIM_CALCULATOR", "Calculator class with exception handling", "classPool", "EN", "ZUIM_DEMO",
    demoCalculator);
  program("legacy-totals", "ZUIM_LEGACY_TOTALS", "Seat totals (obsolete statements)", "report", "DE", "ZUIM_LEGACY",
    demoLegacy);
  program("broken-demo", "ZUIM_BROKEN_DEMO", "Demo with syntax errors", "report", "EN", "$TMP", demoBroken);
  return r;
}

///
unittest {
  CompilerPipeline p;
  assert(p.run(demoHelloWorld).success && p.run(demoFlightReport).success);
  assert(p.run(demoCalculator, ProgramType.classPool).success);
  auto legacy = p.run(demoLegacy);
  assert(legacy.success && legacy.diagnostics.canFind!(d => d.code == "ABAP-I001"));
  auto broken = p.run(demoBroken);
  assert(!broken.success && broken.errors >= 3, broken.diagnostics.map!(d => d.code ~ " " ~ d.text).join("; "));
}
