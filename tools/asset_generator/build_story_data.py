#!/usr/bin/env python3
"""Authoritative source for MERCER SYNDROME story documents.

Running this script (re)generates every file in data/documents/ and the index.
It exists so the narrative content can be edited in one place and re-exported
without hand-editing dozens of JSON files. The game itself only reads the JSON.
"""

import json
import os
import textwrap

DOCUMENTS = []


def doc(doc_id, title, chapter, doc_type, author, date, location, weight, flags, pitty_tag, summary, text):
    DOCUMENTS.append(
        {
            "id": doc_id,
            "title": title,
            "chapter": chapter,
            "type": doc_type,
            "author": author,
            "date": date,
            "location": location,
            "evidence_weight": weight,
            "flags": flags,
            "pitty_tag": pitty_tag,
            "summary": summary,
            "text": textwrap.dedent(text).strip(),
        }
    )


doc(
    "ch01_triage_board", "Triage Board - Ward B Overflow", 1, "board",
    "Charge Nurse A. Reyes", "22 OCT 2006", "St. Jude Asylum, Yard Tent 3", 1,
    ["knows_batch_409b"], "first_document",
    "The night's triage board: 41 patients, 6 restraints, one missing chart.",
    """
    TRANSFER - MERCER DEPT. OF HEALTH
    ST. JUDE ASYLUM / OVERFLOW SORTING - WARD B

    18:40  Evening round completed. Two (2) patients refuse oral medication.
    19:05  Ward B dispensing. Batch barcode reads 409-B. Pharmacy slip says 409-A.
           Called Dr. Chen's office. No answer. Used the stock on hand.
    19:50  Four (4) patients report "the floor is moving". One laughs for eleven
           minutes. Pupils equal, no fever, no trauma.
    20:15  Restraint protocol requested. Orderly Kessner declines to sign.
    20:30  Two patients attempt the east fire door. Gate detail holds the door.
    21:10  Patient #B-114 (male, no wristband) found conscious in Tent 3.
           No chart. No transfer paperwork. He keeps asking where the storm is.

    Nurse note, bottom of board: We are not a sorting point. We are a holding pen
    with a generator. If anyone from the Department asks, this board never existed.
    """,
)

doc(
    "ch01_nurse_note", "Nurse's Pocket Note", 1, "note", "A. Reyes", "22 OCT 2006",
    "Ward B nurse station", 1, ["knows_409b_reaction"], "nurse_note",
    "A nurse's private account of what Batch 409-B did to the ward.",
    """
    I am writing this on the back of a dispensing slip because the log book has
    been taken. Dr. Chen came through at 19:20 and asked for the 409-B cartons.
    I told him we already used them. He looked at the empty shelf for a long time
    and then said, "Then we document a delivery error, not a reaction."

    It is not a delivery error. The people in Ward B are not violent. They are
    terrified of something none of us can see, and they cannot stop describing it.
    Mr. Alderman says the ceiling is full of water and that the water is counting.
    He is wrong about the water. He is not lying.

    The man in Tent 3 has no chart. He has a hospital shirt, no shoes, and a
    scar behind his left ear that is too neat for this building. He asked me
    what day it was. When I told him, he said, "That's not possible."

    If I am transferred before morning, please give this to someone who will
    actually read it.
    """,
)

doc(
    "ch01_transfer_memo", "Signage Instruction - TRANSFER", 1, "memo",
    "Office of the Administrator", "19 OCT 2006", "Main lobby", 1,
    ["knows_transfer_cover"], "transfer_memo",
    "The asylum was rebranded as a Health Department transfer point in three days.",
    """
    MEMORANDUM - INTERNAL DISTRIBUTION ONLY

    Effective 20 October, St. Jude Asylum will operate under the public designation:

        TRANSFER - MERCER DEPT. OF HEALTH

    All exterior signage referencing St. Jude Asylum, Psychiatric Division, is to
    be covered, not removed. The cover panels are stored in the maintenance bay
    behind the boiler room. Do not paint over the old lettering; we may need it.

    Staff are instructed to describe the facility as a temporary overflow site.
    Patient census figures are to be reported to the Department at one third of
    actual occupancy. Do not discuss the research wing. Do not confirm the
    existence of sublevel B2 to any visiting official.

    The contractor detail at the gate reports to Mr. Voss, not to county police.
    If county police arrive, call the office first. Not the other way round.
    """,
)

doc(
    "ch01_security_log", "Gate Detail Log - 22 OCT", 1, "log",
    "Sgt. M. Voss, Vantage Security", "22 OCT 2006", "Main gate post", 1,
    ["knows_gate_detail", "knows_rizor_on_site"], "gate_log",
    "The gate log records two Ost Arcues vehicles and a lockdown order.",
    """
    VANTAGE SECURITY - SITE DETAIL / ST. JUDE
    22 OCT 2006 - NIGHT SHIFT

    17:55  Shift brief. Mr. Voss reads the quarantine line: no entry, no exit,
           no calls to the county. Overtime approved for all posts.
    18:30  Two vehicles arrive, Ost Arcues plates, no manifest. Driver gives the
           name "Rizor" and does not sign in. Passenger stays in the car.
    19:15  East fire door forced from inside. Two patients returned to Ward B.
           No injuries. Restraint straps requested. None issued.
    20:05  Generator load alarm, sublevel. Maintenance says the sump pumps are
           running on one leg.
    20:40  Something in the overflow tents. The gate detail is told to hold the
           perimeter and not to go in. We hold.
    23:10  Contractor on foot, hospital shirt, heading for the loading dock.
           Requested permission to intercept. Permission denied. "Let him move."

    Voss's handwritten margin: The man on foot is not a patient. I have seen his
    face in a file I was not supposed to see. I am not going to be the one who
    writes his name down.
    """,
)

doc(
    "ch01_work_order", "Maintenance Work Order - Sump & Panel", 1, "work_order",
    "Facilities / T. Grady", "21 OCT 2006", "Sublevel B2", 1,
    ["knows_electrical_risk"], "work_order",
    "An unresolved water-ingress job that foreshadows the chain accident.",
    """
    WORK ORDER 06-4471

    LOCATION: sublevel B2, sump trench beside panel B2-3
    REPORTED: standing water in cable trench, 40 mm and rising during rain
    ACTION TAKEN: portable pump placed, trench partially drained
    PARTS REQUIRED: conduit gasket (2), breaker 60A (1), sealant
    STATUS: parts not in stock. Job carried to next week.

    NOTE FROM FACILITIES: Panel B2-3 feeds the east wing lighting, the loading
    dock shutter and the elevator. The panel cover is warped and does not seat.
    Do not operate with standing water. I have asked twice for a shutdown and
    twice been told the research wing cannot go dark.

    If the storm keeps up, the trench will take the pump out. When the pump goes,
    B2-3 is going to be sitting in a puddle. This is not a prediction. It is
    arithmetic.
    """,
)

doc(
    "ch01_intake_sheet", "Intake Sheet - No Chart", 1, "record",
    "Intake desk (unsigned)", "22 OCT 2006", "Tent 3", 0,
    ["knows_lenny_intake"], "lenny_file",
    "The intake form for the man in Tent 3 - a name has been scratched out.",
    """
    MERCER DEPT. OF HEALTH / TEMPORARY OVERFLOW INTAKE
    Patient number: B-114
    Presenting: conscious, oriented to person only, no visible injury
    Belongings: none
    Transfer origin: [OBSCURED - ink]
    Consent to treatment: not obtained
    Chart: pending

    Handwritten, different pen:
    This one is not a transfer. He came in through the service gate with the
    contractor vehicles and was put in a bed because there was nowhere else to
    put him. He had a hospital shirt on when he arrived.

    Scratched out, still legible: L. KESSLER? KESTLER? - see ViJuda roster.
    """,
)

doc(
    "ch02_batch_invoice", "Transfer Invoice - Batch #409-B", 2, "invoice",
    "Ost Arcues / Dr. E. Chen (sig.)", "14 OCT 2006", "Mercer Industrial, dispatch office", 2,
    ["has_409b_invoice", "knows_chen_signed"], "invoice_clue",
    "The warehouse invoice tying Batch 409-B to Dr. Chen's signature.",
    """
    OST ARCUES - INTERNAL TRANSFER / NOT FOR RESALE
    Invoice 409-B-0117

    Consignee: St. Jude Asylum, Ward B dispensing
    Contents:  Beta-batch stabiliser, cartons (12), lot 409-B
    Clearance: PENDING - beta-batch released for laboratory comparison only
    Transport: unmarked van, Vantage Security escort (1)
    Signed out by: E. Chen, Deputy Curator, ViJuda
    Received by: [blank]

    Stamped across the bottom in red:

        DO NOT DISPENSE. BETA LOT. COMPARISON STOCK ONLY.
        DESTROY BY 31 OCT IF NOT RETURNED.

    Someone has written under the stamp, in pencil, in a hand that is trying very
    hard to be calm: "Nobody at the ward has seen this stamp. It arrived in the
    same crate as the ward stock. If it gets dispensed, it will not be a pharmacy
    error. It will be the paperwork."
    """,
)

doc(
    "ch02_dispatch_log", "Dispatch Log - Night Manifest", 2, "log", "Warehouse dispatch",
    "21-22 OCT 2006", "Mercer Industrial, dispatch office", 1,
    ["knows_shipments"], "dispatch_log",
    "Shipments between Ost Arcues and the asylum, including a return that never happened.",
    """
    DISPATCH - BAY 4

    21 OCT 23:10  Van 2 to St. Jude: cartons marked 409-A (6), saline (4),
                  restraint kits (2). Driver Kerrigan.
    22 OCT 01:40  Van 2 returns. Cartons 409-A (6) NOT returned. Driver says the
                  ward kept them. Manifest says the ward requested saline only.
    22 OCT 02:15  Call from Ost Arcues, Dr. Chen: "Do not print the 409-B line."
                  Line struck from manifest. Copy retained in bay binder.
    22 OCT 18:30  Two Ost Arcues cars through the gate. No return logged.
    22 OCT 23:55  County call asking about a quarantine. Told them to call the
                  number on the sign. There is no number on the sign.

    Bay chief's note: I have worked this dock for nine years. I know what a
    paperwork mistake looks like. This is not paperwork.
    """,
)

doc(
    "ch02_quarantine_order", "Quarantine Order - External Copy", 2, "order",
    "Ost Arcues / M. Rizor", "22 OCT 2006", "Security post, industrial gate", 2,
    ["knows_rizor_order", "has_quarantine_order"], "rizor_order",
    "Rizor's order turning the neighborhood into a sealed quarantine zone.",
    """
    OST ARCUES - CONTAINMENT DIRECTIVE 22-B
    DISTRIBUTION: Vantage Security site leads only

    Effective immediately, the four blocks around St. Jude Asylum are designated a
    Department of Health quarantine perimeter. Vantage Security will operate all
    checkpoints under the site lead's authority.

    Rules of engagement:
     1. No entry. No exit. No exceptions, including staff.
     2. Do not engage county or state police. Refer them to the Department liaison.
     3. Anyone leaving the facility perimeter on foot is to be observed, not
        detained, and reported to this office only.
     4. No photography. No media. Confiscate film, do not develop it.
     5. If the facility's basement is compromised, do not enter. Seal it.

    This directive exists to protect the public from a contaminated pharmaceutical
    event. It also exists to protect the project's records from becoming public
    property before they can be reviewed. Both statements are true. I am aware of
    how that reads.

    - M. RIZOR
    """,
)

doc(
    "ch02_security_brief", "Contractor Brief - Vantage Site Detail", 2, "brief",
    "Vantage Security / site lead", "22 OCT 2006", "Security post", 1,
    ["knows_vantage"], "vantage",
    "Private security with no legal standing, told not to look at the basement.",
    """
    SITE BRIEF - READ ALOUD, RETURN TO LEAD

    You are not law enforcement. You have no arrest authority. You have a contract
    and a gate. If a person refuses to stop, you do not chase them into the
    building. You log the time and you call the office.

    The building's basement is a restricted area. If you hear the generator
    change pitch, do not investigate. If you smell burning insulation, do not
    investigate. If someone comes up the stairs saying the water is live, do not
    touch the handrail.

    Your pay is doubled for the quarantine. That is not generosity. It is because
    two of the day shift did not come back for their second shift, and one of them
    left his radio on the desk with the battery drained flat.

    Keep your light off the windows. We have neighbours.
    """,
)

doc(
    "ch02_pitty_dossier", "Personnel Extract - OPERATIVE 'PITTY'", 2, "record",
    "Ost Arcues / ViJuda security", "[date redacted]", "Dispatch office safe", 2,
    ["knows_pitty_identity"], "pitty_identity",
    "A redacted operative file: the man whose matrix Lenny carries.",
    """
    VIJUDA - DONOR MATRIX PROGRAM
    SUBJECT EXTRACT (SECURITY CLEARANCE: CURATOR ONLY)

    Call sign: PITTY
    Service: federal tactical unit (unit designation redacted)
    Years of service: 11
    Commendations: 4 (2 post-incident, details sealed)
    Psychological review: PASSED - "exceptional impulse control, low affect,
    high task persistence, limited empathy index within acceptable range"

    Incident 19-04: team entered a residence on incorrect intelligence. Two
    non-combatants died. The operative's report is three pages long and contains
    the phrase "the decision was mine" four times. No charges. The unit was
    restructured. The operative volunteered for a procedure described to him as
    "not survivable in the conventional sense".

    His stated reason, recorded verbatim: "If something of me is still useful,
    use it. I am finished being a person."

    NOTE: No photograph is kept in this file. Curator's instruction.
    """,
)

doc(
    "ch03_vijuda_protocol", "ViJuda - Protocol Abstract", 3, "protocol",
    "Ost Arcues / ViJuda Program Office", "REV. 3, MAR 2006", "Ost Arcues archive", 2,
    ["knows_protocol", "knows_vijuda"], "protocol",
    "The original ViJuda protocol, written as fiction-safe research language.",
    """
    PROJECT VIJUDA - PROTOCOL ABSTRACT (REV. 3)

    Objective: evaluate whether a structured behavioural matrix derived from a
    consenting donor can be hosted alongside an existing autobiographical self
    without collapse of either.

    The matrix is not a copy of a person. It is a compressed map of habits:
    posture, threat assessment, procedural memory, vocal cadence, and a small set
    of strongly weighted episodes. It cannot think on its own. It reacts.

    Hosts report three stages:
      I.  Intrusion. Unfamiliar reflexes. Dreams in a voice that is not theirs.
      II. Negotiation. The host begins to predict the matrix and argue with it.
      III. Boundary loss. The host cannot reliably identify the origin of a
           decision. This stage was believed to be terminal.

    Our early trials failed at stage II. The host would reject the matrix and the
    matrix would reject the host, and the resulting state was neither. We stopped
    calling it rejection. We called it Mercer Syndrome, after the city.

    THIS DOCUMENT IS RESEARCH FICTION. No procedure described here is medical
    advice or a description of a real intervention.
    """,
)

doc(
    "ch03_lenny_application", "Volunteer Application - L. Kessler", 3, "form",
    "L. Kessler", "07 AUG 2006", "Ost Arcues archive", 2,
    ["knows_lenny_volunteered", "knows_lenny_lie"], "lenny_application",
    "Lenny's own application, and the question he answered dishonestly.",
    """
    VIJUDA HOST PROGRAM - VOLUNTEER APPLICATION

    Name: Leonard Kessler
    Position: Neurobiology, calibration team (6 yrs)
    Reason for applying (free response):

    "I want to finish the work. Trial 0412 set the program back two years and I
    believe the failure was procedural rather than fundamental. I know the
    calibration data better than anyone alive. If the matrix is going to be made
    stable, it should be made stable by someone who understands what went wrong."

    Question 14: Have you been the subject of an internal review in the last
    twenty-four months?
    Answer given: NO.

    Question 15: Are you aware that stage III boundary loss is considered
    irreversible?
    Answer given: YES.

    Curator's annotation: Approved. Note that his answer to 14 is inaccurate.
    He is not lying about the calibration. He is lying about why he wants to be
    inside the experiment instead of beside it.
    """,
)

doc(
    "ch03_chen_stability_memo", "Stability Memo - Dosage Divergence", 3, "memo",
    "Dr. E. Chen", "02 OCT 2006", "Ost Arcues archive", 2,
    ["knows_chen_role", "knows_batch_diverted"], "chen_memo",
    "Chen documents a dosing divergence and quietly diverts a batch.",
    """
    INTERNAL MEMO - STABILITY PROTOCOL / VJ-04

    Host Kessler has tolerated the matrix longer than any previous subject. At day
    38 he still distinguishes his own decisions from matrix-weighted impulses in
    about 80% of recorded choices. That number is falling.

    I have reduced the stabiliser schedule twice without informing the curator.
    The official schedule is designed to keep the host docile enough for
    observation. The reduced schedule keeps him a person. I made a clinical choice
    and then I made a filing choice, and only one of them was medicine.

    Separately: Ward B at St. Jude asked for routine stabiliser stock. The curator
    authorised release of comparison batch 409-B to cover a supply gap. I signed
    the transfer because refusing would have stopped the trial. The batch was not
    cleared for use. The paperwork now says it was 409-A.

    I am writing this down because if the ward event becomes a public event, the
    signature on that invoice will be mine and the decision was not.
    """,
)

doc(
    "ch03_rizor_email", "Printed E-mail - Clean Closure", 3, "email", "M. Rizor",
    "12 OCT 2006", "Ost Arcues archive", 2, ["knows_rizor_plan"], "rizor_plan",
    "Rizor's e-mail about ending the project and the paper trail around it.",
    """
    FROM: M. RIZOR
    TO: [ARCHIVE ADMIN]
    SUBJECT: closure sequence, VJ

    The ViJuda trial will be terminated at the end of the month. I want the
    archive reduced to the regulatory minimum before the Department review.

    Specifically:
     - Trial records 1 through 6 stay. They show a controlled program.
     - Everything after the 0412 incident goes to incineration. Originals only.
       Do not scan. Do not microfilm.
     - Donor material is to be listed as "unrecoverable" in the closure report.
     - The host is to be transferred to a Department facility for observation.
       He is not to be interviewed by anyone outside this office.

    I am aware that this looks like a cover-up. It is a closure. A program that
    cannot survive review cannot protect its patients, and I will not hand a
    half-finished map of a dead man's habits to a committee that will read it as
    a miracle cure.

    Destroy nothing until I sign the closure order in person.
    """,
)

doc(
    "ch03_archive_index", "Archive Index Card - Sealed Boxes", 3, "record",
    "Archive clerk", "OCT 2006", "Ost Arcues archive", 1,
    ["knows_archive_layout"], "archive_index",
    "Index cards showing which boxes were pulled and which were sealed.",
    """
    ARCHIVE - SUBLEVEL, BOX REGISTER (CARDS 41-58)

    41  VJ-01 host screening ......... retained
    42  VJ-02 host screening ......... retained
    43  VJ-03 termination ........... sealed, curator
    44  VJ-04 calibration ........... SEALED, CURATOR, 12 OCT
    45  VJ-04 medical ............... SEALED, CURATOR, 12 OCT
    46  VJ-04 donor ................. [card removed]
    47  Trial 0412 incident ......... SEALED, CURATOR, 13 OCT
    48  409-A inventory ............. retained
    49  409-B inventory ............. [card removed]
    50  Ward B correspondence ....... SEALED, 14 OCT
    51  Ost Arcues HR ............... retained
    52  Mercer City liaison ......... retained

    Clerk's note: Boxes 46 and 49 were pulled on the 13th and have not come back.
    Curator says they are "in review". I have worked here nineteen years. Nobody
    reviews a box by carrying it to the parking garage.
    """,
)

doc(
    "ch04_pitty_history", "Donor Matrix History - VJ-D", 4, "report",
    "ViJuda program office", "SEP 2006", "ViJuda lab archive", 2,
    ["knows_pitty_history", "knows_donor"], "pitty_history",
    "How the Pitty matrix was built, and what it left out.",
    """
    DONOR MATRIX FILE VJ-D

    The donor was a serving tactical operator with eleven years in a unit that is
    not named in this archive. He consented in writing. His consent interview is
    nine minutes long and he does not blink.

    The matrix extraction was performed post-trauma, at his own instruction, after
    an incident that the unit inquiry closed in nine days.

    What the matrix contains: room-clearing procedure, threat triage, weapon
    handling, a preference for doorways on the left, a habit of counting exits,
    and a voice that gives instructions in short sentences.

    What the matrix does not contain: his mother's name, the reason he volunteered,
    or any memory of the two people who died in the residence. Those were not
    selected for compression. The program office decided that guilt was not
    "operationally relevant".

    The host reports that the matrix is calm. He finds this frightening. He says
    a person who has done what the donor did and feels nothing about it is not
    calm. He is unfinished.
    """,
)

doc(
    "ch04_trial_0412", "Trial 0412 - Incident Record", 4, "record",
    "Calibration team / L. Kessler (sig.)", "11 FEB 2006", "ViJuda lab archive", 2,
    ["knows_original_error", "knows_trial_0412"], "trial_0412",
    "The early trial failure that Lenny has spent a year explaining away.",
    """
    TRIAL 0412 - TERMINATION RECORD

    09:10  Integration initiated. Host stable. Matrix load 40%.
    09:44  Host reports "he is not in the room with me, he is in the walls".
    10:02  Load 65%. Host's pulse 148. Stabiliser administered per schedule.
    10:06  Host's own autobiographical recall drops out for 40 seconds. He answers
           three questions in the donor's cadence and does not remember answering.
    10:19  Termination ordered. Load reduced. Host regains orientation at 10:31.
    10:35  Host asks why the procedure was stopped. He is told it was a success.

    Calibration note by L. Kessler: The stabiliser interval was shortened from
    twelve minutes to eight to fit the observation window. I signed the schedule.
    The schedule was the failure. The matrix was doing what a matrix does.

    Curator's comment added later: Trial 0412 is recorded as a procedural success
    with an unplanned interruption. The host was not informed of this correction.
    """,
)

doc(
    "ch04_lenny_letter", "Unsent Letter - L. Kessler", 4, "letter", "L. Kessler",
    "[undated]", "ViJuda lab archive", 1, ["knows_lenny_guilt"], "lenny_letter",
    "A letter Lenny wrote to the family of Trial 0412's host and never sent.",
    """
    Dear Mrs. Alderman,

    I have started this letter eleven times. Each version is shorter than the last
    because each version has less of an excuse in it.

    Your husband did not fail the procedure. I did. I moved the dosing interval to
    fit an observation window that mattered to my team and not to him. When he
    came back he asked me if it had worked, and I said yes.

    He is not catatonic. He is somewhere that I cannot measure and you cannot
    visit. I have read the report I wrote about him. It is accurate in every line
    and wrong in every sentence.

    I have been given the option to enter the program as a host. They think I am
    doing it for the science. I know why I am doing it: if I am inside the
    experiment, I do not have to be the man who explains it.

    I am sorry. That is not a request for anything. It is just the part I can
    still write down.

    Leonard Kessler
    """,
)

doc(
    "ch04_chen_side_note", "Chen - Personal Note", 4, "note", "E. Chen",
    "15 OCT 2006", "ViJuda lab archive", 1, ["knows_chen_pressure"], "chen_note",
    "Chen admits he is being shaped into the fall guy.",
    """
    Rizor asked me today whether I had "considered the optics of the signature".
    He said it kindly. That is how he does it.

    I signed the 409-B release. I also reduced Kessler's stabiliser below the
    official schedule, which is a protocol violation, and I did not log the second
    change. If the archive is purged, the only documents that survive will be the
    ones with my name on them. If the archive survives, the documents that matter
    will have already been destroyed.

    I am not a good man in this story. I am the man who kept the trial alive
    because stopping it would have meant admitting that 0412 was our fault. Rizor
    needed someone who could do the arithmetic and then stop asking questions.
    I was very good at arithmetic.

    If someone reads this: the host is not a container for the donor. He is a
    person who was useful at the wrong moment. There is a difference and it is the
    only difference that matters.
    """,
)

doc(
    "ch04_matrix_map", "Matrix Map - Structural Summary", 4, "technical",
    "ViJuda calibration", "AUG 2006", "ViJuda lab archive", 1,
    ["knows_matrix_structure"], "matrix_map",
    "A high-level description of the matrix architecture (fictional).",
    """
    VJ MATRIX - STRUCTURAL SUMMARY (NON-PROCEDURAL)

    The matrix is organised as weighted behavioural clusters rather than a
    narrative memory. It is closer to a set of reflexes wearing a voice than to a
    second person.

    Cluster weighting (approx.):
      threat triage ............. 0.31
      movement in confined space  0.24
      procedural tool use ....... 0.17
      vocal instruction ......... 0.14
      social judgement .......... 0.06
      autobiographical recall ... 0.02

    The last figure is the problem. The host keeps expecting the matrix to have a
    past. It does not. It has a posture and an opinion about doors.

    Host integration improves when the host argues with the matrix. It degrades
    when the host obeys without comment. Our working hypothesis is that the matrix
    is not trying to take control. It is trying to be useful, and it does not know
    where the host ends.

    This is an artistic research document. It describes a fictional system.
    """,
)

doc(
    "ch05_incineration_order", "Destruction Order - Archive Purge", 5, "order",
    "M. Rizor", "24 OCT 2006", "Ost Arcues, quarantine perimeter", 2,
    ["knows_purge", "has_purge_order"], "purge_order",
    "Rizor orders the physical archive destroyed before the review.",
    """
    OST ARCUES - CLOSURE AUTHORISATION

    At 06:00 on 26 October the archive incinerator will be brought online for a
    scheduled maintenance burn. The following are cleared for destruction:

      Boxes 43, 44, 45, 47, 50 - originals only.
      VJ-04 host calibration tapes.
      Donor material VJ-D (all).
      Ward B correspondence, including the dispensing slips.

    The closure report will state that the archive was damaged by water ingress
    during the storm and that the affected material was unrecoverable.

    This order is not an admission. It is a decision about what the public record
    will be able to support. If ViJuda is remembered as a failure, every patient
    who improved under it will be remembered as a victim of something that never
    worked. I will not hand that to a review board.

    I will sign this in person, as I said I would.

    - M. RIZOR
    """,
)

doc(
    "ch05_quarantine_grid", "Blockade Map - Notes", 5, "map",
    "Vantage Security", "23 OCT 2006", "City checkpoint", 1,
    ["knows_blockade_gaps"], "blockade",
    "Security notes identifying the drain route through the blockade.",
    """
    QUARANTINE GRID - SECTOR 4

    Checkpoints: A (asylum gate), B (Foundry St), C (Canal access road),
    D (service rail spur).

    Manpower: 14 contracted, 3 per checkpoint, 2 roving. County police are not
    inside the perimeter. They have been given a phone number that rings in an
    empty office after 18:00.

    Gaps:
     - The storm drain under Canal access road is 900 mm at the mouth and drops to
       600 mm at the second chamber. We cannot block it without heavy equipment.
       Nobody on this contract is going into it. Signs posted instead.
     - The rail spur gate has a chain and no lock. It has had a chain and no lock
       since 1998.
     - The Foundry St checkpoint is covered by one light. The light is ours. It
       flickers when the asylum generator loads up. When it flickers, the post
       is blind for about four seconds.

    If the subject is moving on foot, he will use the drain or the spur. He is a
    scientist, not a rat, so probably the spur. Put the senior man on the spur.
    """,
)

doc(
    "ch05_guard_roster", "Detail Roster - Gaps", 5, "roster", "Vantage Security",
    "24 OCT 2006", "City checkpoint", 1, ["knows_roster"], "roster",
    "Shift roster showing the blockade is thinner than it looks.",
    """
    DETAIL ROSTER - 24 OCT

    Post A (asylum gate) ...... 3 on, 1 sick, 1 no-show
    Post B (Foundry St) ....... 3 on, 1 reassigned to archive escort
    Post C (Canal road) ....... 2 on, both new hires, one without site induction
    Post D (rail spur) ........ 1 on, senior, requesting relief since 22:00
    Roving .................... 2, both on archive escort until 05:00

    Total effective strength: 9 for a four-block perimeter.

    Note from site lead: The archive escort is paid at triple rate. Nobody asked
    what is being escorted. Two men have already said they will not go back into
    the annex after dark, and I am not going to write down why.

    The client keeps saying the perimeter is a formality. Nine men for four
    blocks, with one light on Foundry Street. It is not a formality. It is a
    suggestion.
    """,
)

doc(
    "ch06_original_error", "Original Error - Calibration Autopsy", 6, "report",
    "Ost Arcues internal review (draft)", "OCT 2006", "ViJuda lab archive", 2,
    ["knows_error_detail", "has_original_error"], "original_error",
    "The technical truth of Trial 0412: Lenny shortened the stabiliser interval.",
    """
    INCIDENT REVIEW - TRIAL 0412 (DRAFT, NOT FILED)

    Finding 1: The matrix load did not exceed tolerance. The host's reaction was
    consistent with a compressed stabiliser interval, not with matrix overflow.

    Finding 2: The interval was changed from twelve minutes to eight minutes at
    08:55 on the morning of the trial. The change was authorised verbally by the
    calibration lead and entered into the schedule after the fact.

    Finding 3: The calibration lead was L. Kessler. The observation window was
    scheduled to close at 10:30 because the curator had a Department briefing at
    11:00. The interval was shortened to fit the briefing, not the patient.

    Finding 4: The review was not filed. The curator's office instructed that the
    trial be recorded as a success with an unplanned interruption.

    Reviewer's closing note: This was not a mistake in the sense of an accident.
    It was a small, reasonable, well-documented decision made by a competent man
    who wanted the work to continue. That is the kind of mistake this program
    produces. It will produce it again.
    """,
)

doc(
    "ch06_pitty_failure", "Donor Incident 19-04 - Extract", 6, "record",
    "Unit inquiry (sealed)", "2005", "ViJuda lab archive", 2,
    ["knows_pitty_failure", "pitty_trust_gate"], "pitty_failure",
    "The donor's own failure: an order he followed that he cannot argue away.",
    """
    INCIDENT 19-04 - EXTRACT FROM UNIT INQUIRY

    The team entered a residence on the second floor of a row house on the basis of
    a vehicle registration that had been sold three months earlier. The occupants
    were a family of four and one unrelated adult.

    The donor was the second man through the door. He identified a figure at the
    end of the hallway as armed. The figure was holding a table lamp. The donor's
    report states that he fired twice, that the figure fell, and that he then
    cleared the remaining rooms in eleven seconds.

    The inquiry found the intelligence at fault. The donor was cleared. In his
    report he wrote: "The intelligence was wrong. The decision was mine."

    He requested reassignment the same week. He requested the ViJuda interview two
    months later. His stated reason for donating his matrix was that he wanted the
    useful part of himself to outlive the part that had made that decision.

    The program accepted the donation and discarded the part he was trying to
    leave behind.
    """,
)

doc(
    "ch06_interview_transcript", "Post-Integration Interview - Day 51", 6,
    "transcript", "ViJuda observation", "16 OCT 2006", "ViJuda lab", 2,
    ["knows_blurring"], "blurring",
    "An interview where the host answers in the donor's voice.",
    """
    OBSERVER: Who decided to take the east stairwell yesterday?
    HOST: I did.
    OBSERVER: Why?
    HOST: Because it has one entrance and a window at the turn.
    OBSERVER: That is not your reasoning.
    HOST: ... No.
    OBSERVER: Whose is it?
    HOST: I don't know. It arrived whole. I didn't build the sentence.
    OBSERVER: Do you feel threatened?
    HOST: I feel corrected. Like someone is standing behind me improving my
            answers before I give them.
    OBSERVER: Is that person present now?
    HOST: He doesn't like that word. He says he is not a person, he is a method.
    OBSERVER: Do you agree?
    HOST: I agree that he says it. I don't know if I agree with it. I can't find
            the edge of the thought.

    Observer note: The host's cadence changed twice during the interview without
    a pause. The second change lasted nine seconds. During that time he answered
    three questions correctly and denied being able to feel pain.
    """,
)

doc(
    "ch07_rizor_testimony", "Rizor - Private Recording Transcript", 7,
    "transcript", "M. Rizor", "25 OCT 2006", "Ost Arcues, curator's office", 2,
    ["knows_rizor_motive", "has_rizor_testimony"], "rizor_motive",
    "Rizor explains himself, without becoming a cartoon.",
    """
    [Recording begins mid-sentence.]

    ... because I am not afraid of the review. I am afraid of the review being
    correct.

    Do you understand what we built? A man who could not live with what he did
    gave us the useful part of himself. A man who could not admit what he did
    agreed to carry it. Between them they have survived fifty-one days. Nobody in
    this field has done that. If this becomes a scandal, that sentence never gets
    written. It becomes a crime scene photograph and a paragraph about a dead
    family in a row house.

    I have done things in this program that I will not defend in a courtroom. I
    diverted the batch because the ward supply ran out and the trial could not
    stop. I ordered the archive purged because a review board reads paper, and
    paper cannot hold the difference between a failure and a mistake.

    I know how that sounds. It sounds like a man protecting his career. It is not.
    My career ended at 0412. What I am protecting is the only thing I have left,
    which is the claim that this was worth something.

    If Kessler reaches the archive, he will burn it all down and call it honesty.
    He is not wrong. He is just not the one who has to live in the wreckage.
    """,
)

doc(
    "ch07_destruction_protocol", "Incineration Protocol - Annex B", 7, "protocol",
    "Ost Arcues facilities", "OCT 2006", "Ost Arcues annex", 1,
    ["knows_incinerator"], "incinerator",
    "How the archive is destroyed, and how to stop it.",
    """
    ANNEX B - DOCUMENT DESTRUCTION PROTOCOL

    1. Confirm incinerator main gas valve OPEN and pilot lit.
    2. Load boxes through the north hopper only. South hopper is seized.
    3. Burn cycle: 40 minutes. Temperature indicator must remain in the amber band.
    4. Do not load magnetic media with paper. Media go to the degaussing cabinet.
    5. Emergency stop is the red lever on the east wall, not the panel button.
    6. If the fire suppression triggers, evacuate. The archive is designed to
       fail closed: the doors seal and the room fills with inert gas.

    Handwritten addition: I disabled the gas suppression on the north side so the
    hopper would not seal during loading. It will not pass inspection. It will
    also mean the room does not kill anyone if the cycle goes wrong.

    If someone is trying to stop the burn, the gas line is the fastest way. Do not
    hit the emergency stop unless you want every door in the annex to lock with
    you on the wrong side.
    """,
)

doc(
    "ch07_chen_confession", "Dr. Chen - Statement (Unsigned)", 7, "statement",
    "E. Chen", "25 OCT 2006", "Ost Arcues, quarantine perimeter", 2,
    ["chen_trust", "knows_chen_confession"], "chen_confession",
    "Chen's confession, written to be handed over, not filed.",
    """
    I am writing this to be carried out of the building, not filed in it. If you
    are reading it, you are probably not Ost Arcues staff.

    I signed the 409-B transfer. I also reduced the host's stabiliser below the
    approved schedule for eleven days. Both of those are true. Only one of them
    is on a form.

    The ward event killed people. Not the way the newspapers will write it - they
    will write "riot" and "psychotic episode" and it will be ugly and simplified.
    What actually happened is that five hundred people were given a comparison
    batch because a supply line failed and nobody wanted to stop a trial for a
    procurement problem. Three of them are dead. One of them was a nurse who
    stayed to hold a door.

    I can give you the storage location of the surviving original documents. I can
    also give you something Rizor does not know exists: a copy of the donor matrix
    verification tape. It is in the tape recorder that was taken from me.

    I am not asking to be forgiven. I am asking that the record be complete. A
    complete record is the only thing that makes the deaths mean something other
    than "a program continued".
    """,
)

doc(
    "ch08_final_report", "Closure Report - MERCER SYNDROME", 8, "report",
    "Ost Arcues / VJ program", "26 OCT 2006", "Ost Arcues annex", 2,
    ["knows_truth", "has_final_report"], "final_report",
    "The final report: the syndrome named, the project closed, the host unaccounted for.",
    """
    PROJECT VIJUDA - CLOSURE REPORT (DRAFT)

    Outcome: terminated. Host status: unaccounted for. Donor material: unrecoverable.

    Clinical summary: The program produced one sustained integration beyond day
    thirty. The host retained autobiographical continuity well beyond the expected
    boundary, at the cost of an unreliable sense of agency. The donor matrix did
    not take control. It exerted continuous, small corrections which the host came
    to experience as his own judgement.

    We have named this state Mercer Syndrome after the city in which it was first
    observed. It is characterised by:
       - fluent internal dialogue with a non-autonomous behavioural complex,
       - loss of confidence in the origin of decisions,
       - preservation of the ability to act, including morally,
       - and, in the only subject to reach this stage, a refusal to resolve it.

    The last point is not clinical. It is the reason the program is being closed.

    The host was offered a controlled termination of the matrix. He did not accept
    and he did not refuse. He asked whether the donor would be told.

    I have no answer for that question. I am writing it here so that whoever reads
    this file understands that the question was asked, and that the program that
    created it could not answer it.
    """,
)

doc(
    "ch08_lenny_notes", "Lenny - Notes Left in the Annex", 8, "note", "L. Kessler",
    "26 OCT 2006", "Ost Arcues annex", 1, ["lenny_reflection"], "lenny_reflection",
    "Lenny's own notes on what he has decided to do with the truth.",
    """
    Things I know:

    My name is Leonard Kessler. I shortened a stabiliser interval to fit a
    briefing. A man who trusted me is gone in a way that has no visiting hours.

    The voice in my head is called Pitty because the file called him that and he
    has not corrected it. He is not a ghost. He is a set of habits with an
    opinion about doorways, and lately he has started asking me questions.

    Today he asked: "If you delete me, what happens to the two people I killed?"
    I said I didn't know. He said, "Then don't pretend deleting me is justice.
    It is housekeeping."

    Things I don't know:
    Whether I am still the one deciding.
    Whether it matters, if the decision is the right one.
    Whether telling the truth will help anyone who is still alive.

    If someone finds this: I am going to the incinerator. Not to burn anything.
    To make the archive survive the storm. Whatever happens after that, the record
    stays. That is the only sentence I can still sign my name to.
    """,
)

doc(
    "ch08_pitty_last", "Pitty - Final Comment (Unfiled)", 8, "note",
    "Matrix transcription", "26 OCT 2006", "Ost Arcues annex", 1,
    ["pitty_final"], "pitty_last",
    "Pitty's own final words, transcribed during the last interview.",
    """
    [Transcribed from host interview, day 55. The host was asked to repeat the
    matrix's last unprompted statement.]

    "You keep asking which of us is real. Wrong question. We are both habits.
    Yours is newer. Mine has better aim.

    I did not choose you because you were weak. I chose the only host in that
    building who was still arguing with himself. Everyone else wanted the answer.
    You wanted the argument.

    I am not going to disappear if you tell the truth. I am going to become the
    part of you that checks the exits while you talk to the police.

    That is the deal. You don't get to be one person again. You get to be a person
    who knows what he is carrying.

    Whatever you say at that incinerator, say it in your own voice. Then let me
    check the room."

    Observer note: the host repeated the passage accurately, then asked to stop.
    His heart rate was 96. He did not appear to be afraid.
    """,
)


def main():
    out_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "data", "documents")
    os.makedirs(out_dir, exist_ok=True)
    names = []
    seen = set()
    for entry in DOCUMENTS:
        if entry["id"] in seen:
            raise ValueError("duplicate document id: " + entry["id"])
        seen.add(entry["id"])
        filename = entry["id"] + ".json"
        names.append(filename)
        with open(os.path.join(out_dir, filename), "w", encoding="utf-8") as handle:
            json.dump(entry, handle, indent=2, ensure_ascii=False)
            handle.write("\n")
    with open(os.path.join(out_dir, "index.json"), "w", encoding="utf-8") as handle:
        json.dump({"documents": names}, handle, indent=2)
        handle.write("\n")
    print("Built %d documents in %s" % (len(names), out_dir))


if __name__ == "__main__":
    main()
