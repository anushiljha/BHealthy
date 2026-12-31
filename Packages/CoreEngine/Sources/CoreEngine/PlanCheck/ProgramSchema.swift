/// The program spec's JSON Schema, the same rules `tools/validate_plan.py`
/// reads from `docs/specs/program.schema.json`. It is copied here so the app
/// needs no resource files, and a test fails if the two ever differ: change
/// the schema there, then paste it here.
enum ProgramSchema {
    static let json = #"""
        {
          "$schema": "https://json-schema.org/draft/2020-12/schema",
          "$id": "https://github.com/anushiljha/BHealthy/blob/main/docs/specs/program.schema.json",
          "title": "BHealthy program spec 1.4",
          "description": "A training plan the app can import. The rules are explained in program-spec.md next to this file. Checks that need the whole file, such as ids that must exist, live in tools/validate_plan.py.",
          "type": "object",
          "additionalProperties": false,
          "required": ["spec_version", "name", "units", "phases", "weeks", "progression", "rest", "gyms", "workouts", "exercises"],
          "properties": {
            "$schema": {
              "description": "Optional path to this schema, so editors can check the file while you type. The app ignores it.",
              "type": "string",
              "maxLength": 300
            },
            "spec_version": {
              "description": "The version of this format the file is written in.",
              "enum": ["1.0", "1.1", "1.2", "1.3", "1.4"]
            },
            "name": { "$ref": "#/$defs/name" },
            "notes": { "$ref": "#/$defs/notes" },
            "units": {
              "description": "Pounds only for now.",
              "enum": ["lb"]
            },
            "restart_after_days_off": {
              "description": "After this many days without a session, the app asks before restarting the rotation at its first workout.",
              "type": "integer",
              "minimum": 1,
              "maximum": 60,
              "default": 7
            },
            "weekly_target": {
              "description": "Lifts a week, Monday to Sunday: floor makes a good week, full a full one. Left out, full is one pass through the phase's rotation, up to 6, and floor is one below it.",
              "type": "object",
              "additionalProperties": false,
              "required": ["floor", "full"],
              "properties": {
                "floor": { "type": "integer", "minimum": 1, "maximum": 6 },
                "full": { "type": "integer", "minimum": 1, "maximum": 6 }
              }
            },
            "phases": {
              "description": "Blocks of the plan, each with its own rotation. The first phase is where you start; later ones are switched to by hand.",
              "type": "array",
              "minItems": 1,
              "maxItems": 10,
              "items": { "$ref": "#/$defs/phase" }
            },
            "weeks": { "$ref": "#/$defs/weeks" },
            "progression": { "$ref": "#/$defs/progression" },
            "rest": {
              "description": "Default rest, used by every block without its own.",
              "$ref": "#/$defs/rest"
            },
            "gyms": {
              "type": "array",
              "minItems": 1,
              "maxItems": 10,
              "items": { "$ref": "#/$defs/gym" }
            },
            "warmups": {
              "type": "array",
              "maxItems": 10,
              "items": { "$ref": "#/$defs/warmup" }
            },
            "walk_run": { "$ref": "#/$defs/walk_run" },
            "routine": { "$ref": "#/$defs/routine" },
            "workouts": {
              "type": "array",
              "minItems": 1,
              "maxItems": 30,
              "items": { "$ref": "#/$defs/workout" }
            },
            "exercises": {
              "description": "Every exercise the plan names once, including swaps. Slots point here by id.",
              "type": "array",
              "minItems": 1,
              "maxItems": 300,
              "items": { "$ref": "#/$defs/exercise" }
            }
          },

          "$defs": {
            "id": {
              "description": "A stable name in lowercase letters, digits and single hyphens. Logged sets point at ids, so keep an id when you rename the thing it names.",
              "type": "string",
              "pattern": "^[a-z0-9]+(-[a-z0-9]+)*$",
              "maxLength": 48
            },
            "name": { "type": "string", "minLength": 1, "maxLength": 80 },
            "text": { "type": "string", "minLength": 1, "maxLength": 400 },
            "notes": { "type": "string", "minLength": 1, "maxLength": 2000 },

            "sets": {
              "description": "A number of sets, or a [min, max] pair such as [2, 3].",
              "oneOf": [
                { "type": "integer", "minimum": 1, "maximum": 10 },
                { "$ref": "#/$defs/pair", "items": { "type": "integer", "minimum": 1, "maximum": 10 } }
              ]
            },
            "reps": {
              "oneOf": [
                { "type": "integer", "minimum": 1, "maximum": 100 },
                { "$ref": "#/$defs/pair", "items": { "type": "integer", "minimum": 1, "maximum": 100 } }
              ]
            },
            "seconds": {
              "oneOf": [
                { "type": "integer", "minimum": 1, "maximum": 600 },
                { "$ref": "#/$defs/pair", "items": { "type": "integer", "minimum": 1, "maximum": 600 } }
              ]
            },
            "meters": {
              "oneOf": [
                { "type": "integer", "minimum": 1, "maximum": 1000 },
                { "$ref": "#/$defs/pair", "items": { "type": "integer", "minimum": 1, "maximum": 1000 } }
              ]
            },
            "steps": {
              "oneOf": [
                { "type": "integer", "minimum": 1, "maximum": 500 },
                { "$ref": "#/$defs/pair", "items": { "type": "integer", "minimum": 1, "maximum": 500 } }
              ]
            },
            "rir": {
              "description": "Reps in reserve: how many more clean reps you could have done. 0 means failure.",
              "oneOf": [
                { "type": "integer", "minimum": 0, "maximum": 10 },
                { "$ref": "#/$defs/pair", "items": { "type": "integer", "minimum": 0, "maximum": 10 } }
              ]
            },
            "rest_seconds": {
              "oneOf": [
                { "type": "integer", "minimum": 0, "maximum": 600 },
                { "$ref": "#/$defs/pair", "items": { "type": "integer", "minimum": 0, "maximum": 600 } }
              ]
            },
            "week_numbers": {
              "description": "Plan weeks, counted from the first logged session: one week, or a [first, last] pair.",
              "oneOf": [
                { "type": "integer", "minimum": 1, "maximum": 104 },
                { "$ref": "#/$defs/pair", "items": { "type": "integer", "minimum": 1, "maximum": 104 } }
              ]
            },
            "pair": {
              "description": "[min, max]. The validator checks that min is not above max.",
              "type": "array",
              "minItems": 2,
              "maxItems": 2
            },

            "phase": {
              "type": "object",
              "additionalProperties": false,
              "required": ["id", "name", "rotation"],
              "properties": {
                "id": { "$ref": "#/$defs/id" },
                "name": { "$ref": "#/$defs/name" },
                "rotation": {
                  "description": "Workout ids in the order they repeat, whatever the weekday.",
                  "type": "array",
                  "minItems": 1,
                  "maxItems": 10,
                  "items": { "$ref": "#/$defs/id" }
                },
                "notes": { "$ref": "#/$defs/notes" }
              }
            },

            "weeks": {
              "description": "How effort and set counts change from week to week.",
              "type": "object",
              "additionalProperties": false,
              "required": ["types", "default_type"],
              "properties": {
                "length": {
                  "description": "How many weeks the plan runs, for showing 'week 3 of 8'. The plan keeps going after it.",
                  "type": "integer",
                  "minimum": 1,
                  "maximum": 104
                },
                "types": {
                  "description": "The kinds of week the plan uses. A type no calendar entry names is kept for weeks you pick yourself, such as a lighter week.",
                  "type": "array",
                  "minItems": 1,
                  "maxItems": 10,
                  "items": { "$ref": "#/$defs/week_type" }
                },
                "default_type": {
                  "description": "The week type for every week the calendar doesn't list.",
                  "$ref": "#/$defs/id"
                },
                "calendar": {
                  "description": "Weeks that use a different type than the default.",
                  "type": "array",
                  "maxItems": 52,
                  "items": {
                    "type": "object",
                    "additionalProperties": false,
                    "required": ["weeks", "type"],
                    "properties": {
                      "weeks": { "$ref": "#/$defs/week_numbers" },
                      "type": { "$ref": "#/$defs/id" }
                    }
                  }
                }
              }
            },
            "week_type": {
              "type": "object",
              "additionalProperties": false,
              "required": ["id", "name", "rir"],
              "properties": {
                "id": { "$ref": "#/$defs/id" },
                "name": { "$ref": "#/$defs/name" },
                "rir": {
                  "description": "Target RIR for every set whose slot doesn't set its own.",
                  "$ref": "#/$defs/rir"
                },
                "rir_overrides_slots": {
                  "description": "When true, this week's RIR replaces the slots' own targets too, as in an easing-in or lighter week.",
                  "type": "boolean",
                  "default": false
                },
                "max_sets": {
                  "description": "Caps every slot at this many sets.",
                  "type": "integer",
                  "minimum": 1,
                  "maximum": 10
                },
                "notes": { "$ref": "#/$defs/notes" }
              }
            },

            "progression": {
              "type": "object",
              "additionalProperties": false,
              "required": ["method"],
              "properties": {
                "method": {
                  "description": "double_progression: keep a weight until every set reaches the top of its range, then add the exercise's weight step next session.",
                  "enum": ["double_progression"]
                },
                "deload": {
                  "description": "After this many sessions in a row with a failed set on the same exercise, drop its weight by about this percent.",
                  "type": "object",
                  "additionalProperties": false,
                  "required": ["after_failed_sessions", "percent"],
                  "properties": {
                    "after_failed_sessions": { "type": "integer", "minimum": 1, "maximum": 10 },
                    "percent": { "type": "integer", "minimum": 1, "maximum": 50 }
                  }
                },
                "notes": { "$ref": "#/$defs/notes" }
              }
            },

            "rest": {
              "type": "object",
              "additionalProperties": false,
              "required": ["within_round", "after_round"],
              "properties": {
                "within_round": {
                  "description": "Seconds of rest after every exercise of a round except its last, such as after A1.",
                  "$ref": "#/$defs/rest_seconds"
                },
                "after_round": {
                  "description": "Seconds of rest after the last exercise of a round, such as after A2, and between straight sets.",
                  "$ref": "#/$defs/rest_seconds"
                }
              }
            },

            "gym": {
              "type": "object",
              "additionalProperties": false,
              "required": ["id", "name"],
              "properties": {
                "id": { "$ref": "#/$defs/id" },
                "name": { "$ref": "#/$defs/name" },
                "default": {
                  "description": "Exactly one gym is the default.",
                  "type": "boolean",
                  "default": false
                },
                "substitutes": {
                  "description": "At this gym, run the workout on the right instead of the rotation workout on the left.",
                  "type": "object",
                  "maxProperties": 30,
                  "propertyNames": { "$ref": "#/$defs/id" },
                  "additionalProperties": { "$ref": "#/$defs/id" }
                },
                "notes": { "$ref": "#/$defs/notes" }
              }
            },

            "warmup": {
              "type": "object",
              "additionalProperties": false,
              "required": ["id", "name", "items"],
              "properties": {
                "id": { "$ref": "#/$defs/id" },
                "name": { "$ref": "#/$defs/name" },
                "minutes": { "type": "integer", "minimum": 1, "maximum": 60 },
                "items": {
                  "description": "A checklist you can tick or skip. Nothing here is logged as a set.",
                  "type": "array",
                  "minItems": 1,
                  "maxItems": 20,
                  "items": {
                    "type": "object",
                    "additionalProperties": false,
                    "required": ["name"],
                    "properties": {
                      "name": { "$ref": "#/$defs/name" },
                      "dose": {
                        "description": "How much, as written: '5 min', '4 per side', '12'.",
                        "type": "string",
                        "minLength": 1,
                        "maxLength": 40
                      },
                      "cue": { "$ref": "#/$defs/text" }
                    }
                  }
                },
                "ramp_up": {
                  "description": "Lighter sets on the workout's first exercise, as a percent of its working weight.",
                  "type": "array",
                  "maxItems": 5,
                  "items": {
                    "type": "object",
                    "additionalProperties": false,
                    "required": ["percent", "reps"],
                    "properties": {
                      "percent": { "type": "integer", "minimum": 10, "maximum": 95 },
                      "reps": { "type": "integer", "minimum": 1, "maximum": 20 }
                    }
                  }
                }
              }
            },

            "walk_run": {
              "description": "A running plan in stages, from walking with a little jogging to running without a break. Left out, the app shows no walk-runs.",
              "type": "object",
              "additionalProperties": false,
              "required": ["warmup_seconds", "cooldown_seconds", "runs_per_stage", "stages"],
              "properties": {
                "warmup_seconds": {
                  "description": "Brisk walking before the first jog. 0 for none.",
                  "type": "integer",
                  "minimum": 0,
                  "maximum": 1800
                },
                "cooldown_seconds": {
                  "description": "Easy walking after the last round. 0 for none.",
                  "type": "integer",
                  "minimum": 0,
                  "maximum": 1800
                },
                "runs_per_stage": {
                  "description": "Whole runs at a stage before the next one is suggested, if the last felt manageable.",
                  "type": "integer",
                  "minimum": 1,
                  "maximum": 20
                },
                "stages": {
                  "description": "In the order you go through them.",
                  "type": "array",
                  "minItems": 1,
                  "maxItems": 30,
                  "items": { "$ref": "#/$defs/run_stage" }
                },
                "cues": {
                  "description": "A line shown during each part.",
                  "type": "object",
                  "additionalProperties": false,
                  "properties": {
                    "warmup": { "$ref": "#/$defs/text" },
                    "jog": { "$ref": "#/$defs/text" },
                    "walk": { "$ref": "#/$defs/text" },
                    "cooldown": { "$ref": "#/$defs/text" }
                  }
                },
                "notes": { "$ref": "#/$defs/notes" }
              }
            },

            "routine": {
              "description": "A short routine for home or a day off, one move at a time. Left out, the app shows none.",
              "type": "object",
              "additionalProperties": false,
              "required": ["name", "moves"],
              "properties": {
                "name": { "$ref": "#/$defs/name" },
                "minutes": { "type": "integer", "minimum": 1, "maximum": 60 },
                "moves": {
                  "description": "In the order you do them. None of them is logged as a set.",
                  "type": "array",
                  "minItems": 1,
                  "maxItems": 20,
                  "items": { "$ref": "#/$defs/routine_move" }
                },
                "notes": { "$ref": "#/$defs/notes" }
              }
            },
            "routine_move": {
              "type": "object",
              "additionalProperties": false,
              "required": ["name"],
              "properties": {
                "name": { "$ref": "#/$defs/name" },
                "dose": {
                  "description": "How much, as written: '2 × 10', '8 per side'.",
                  "type": "string",
                  "minLength": 1,
                  "maxLength": 40
                },
                "cue": { "$ref": "#/$defs/text" },
                "hold": {
                  "description": "For a move you hold: the app times each one. Two rounds on both sides is 4 times.",
                  "type": "object",
                  "additionalProperties": false,
                  "required": ["seconds", "times"],
                  "properties": {
                    "seconds": { "type": "integer", "minimum": 5, "maximum": 300 },
                    "times": { "type": "integer", "minimum": 1, "maximum": 20 }
                  }
                }
              }
            },
            "run_stage": {
              "description": "Rounds of a jog and then a walk. The last round's walk counts too.",
              "type": "object",
              "additionalProperties": false,
              "required": ["id", "rounds", "jog_seconds"],
              "properties": {
                "id": { "$ref": "#/$defs/id" },
                "rounds": { "type": "integer", "minimum": 1, "maximum": 20 },
                "jog_seconds": { "type": "integer", "minimum": 10, "maximum": 7200 },
                "walk_seconds": {
                  "description": "Left out for one round without a break.",
                  "type": "integer",
                  "minimum": 10,
                  "maximum": 1800
                }
              }
            },

            "workout": {
              "type": "object",
              "additionalProperties": false,
              "required": ["id", "name", "blocks"],
              "properties": {
                "id": { "$ref": "#/$defs/id" },
                "name": { "$ref": "#/$defs/name" },
                "minutes": {
                  "description": "About how long the workout takes, warm-up included.",
                  "type": "integer",
                  "minimum": 5,
                  "maximum": 180
                },
                "warmup": { "$ref": "#/$defs/id" },
                "blocks": {
                  "description": "Run in order. Blocks are labeled A, B, C… by position, and a block with more than one slot numbers them: A1, A2.",
                  "type": "array",
                  "minItems": 1,
                  "maxItems": 12,
                  "items": { "$ref": "#/$defs/block" }
                },
                "finisher": {
                  "description": "What follows the lifting, such as easy cardio. Shown, not logged, in this version.",
                  "$ref": "#/$defs/text"
                },
                "notes": { "$ref": "#/$defs/notes" }
              }
            },
            "block": {
              "description": "One exercise done as straight sets, or two or more done as a superset: one set of each per round.",
              "type": "object",
              "additionalProperties": false,
              "required": ["slots"],
              "properties": {
                "slots": {
                  "type": "array",
                  "minItems": 1,
                  "maxItems": 4,
                  "items": { "$ref": "#/$defs/slot" }
                },
                "rest": {
                  "description": "Replaces the plan's default rest for this block.",
                  "$ref": "#/$defs/rest"
                }
              }
            },
            "slot": {
              "description": "One exercise's place in a block: its sets, target, effort, cue and ranked swaps. Exactly one of reps, seconds, meters or steps.",
              "type": "object",
              "additionalProperties": false,
              "required": ["exercise", "sets"],
              "properties": {
                "exercise": { "$ref": "#/$defs/id" },
                "sets": { "$ref": "#/$defs/sets" },
                "reps": { "$ref": "#/$defs/reps" },
                "seconds": { "$ref": "#/$defs/seconds" },
                "meters": { "$ref": "#/$defs/meters" },
                "steps": { "$ref": "#/$defs/steps" },
                "rir": {
                  "description": "Overrides the week's RIR for every set of this slot.",
                  "$ref": "#/$defs/rir"
                },
                "last_set_rir": {
                  "description": "Overrides the RIR for the slot's last set only.",
                  "$ref": "#/$defs/rir"
                },
                "cue": { "$ref": "#/$defs/text" },
                "swaps": {
                  "description": "Exercise ids to use instead, best first, with the same sets and target.",
                  "type": "array",
                  "maxItems": 5,
                  "uniqueItems": true,
                  "items": { "$ref": "#/$defs/id" }
                }
              },
              "oneOf": [
                { "required": ["reps"] },
                { "required": ["seconds"] },
                { "required": ["meters"] },
                { "required": ["steps"] }
              ]
            },

            "exercise": {
              "type": "object",
              "additionalProperties": false,
              "required": ["id", "name", "load"],
              "properties": {
                "id": { "$ref": "#/$defs/id" },
                "name": { "$ref": "#/$defs/name" },
                "load": {
                  "description": "What the logged weight means. per_hand: one dumbbell's weight. total: everything on the stack, or the single weight you hold; one side where it loads with plates. assistance: help from an assist machine, so lower is stronger. bodyweight: any added weight, usually 0.",
                  "enum": ["per_hand", "total", "assistance", "bodyweight"]
                },
                "loaded_with": {
                  "description": "What you load, and so what the weight is drawn as. Left out, per_hand means a dumbbell and anything else a pin. A total exercise loaded with plates is counted one side, without the bar.",
                  "enum": ["plates", "pin", "dumbbell"]
                },
                "per_side": {
                  "description": "Reps and times count for each side, such as a one-arm row.",
                  "type": "boolean",
                  "default": false
                },
                "drop_sets": {
                  "description": "Whether a set may carry drops: lower weights done straight after, still one set.",
                  "type": "boolean",
                  "default": false
                },
                "weight_step": {
                  "description": "Starting step for the weight control, in pounds. The app remembers your own step per exercise and gym.",
                  "enum": [0.5, 1, 2.5, 5],
                  "default": 5
                },
                "notes": { "$ref": "#/$defs/notes" }
              }
            }
          }
        }
        """#
}
