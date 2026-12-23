#!/usr/bin/env python3
"""Generates the dialogue trees, Pitty commentary pool, chapter table and the
three ending documents. The game reads the resulting JSON at runtime.
"""

import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def write(relative_path, data):
    path = os.path.join(ROOT, relative_path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(data, handle, indent=2, ensure_ascii=False)
        handle.write("\n")


def line(node_id, speaker, text, next_id="", choices=None, pause=0.0):
    node = {"id": node_id, "speaker": speaker, "text": text, "next": next_id}
    if choices:
        node["choices"] = choices
    if pause:
        node["pause"] = pause
    return node


def choice(text, next_id, effects=None):
    node = {"text": text, "next": next_id}
    if effects:
        node["effects"] = effects
    return node


DIALOGUES = {
    "ch01_wakeup": {
        "id": "ch01_wakeup",
        "speaker_default": "PITTY",
        "priority": 10,
        "nodes": [
            line("start", "PITTY", "Don't move. Count the exits before you open your eyes."),
            line("n1", "LENNY", "Who is this?"),
            line("n2", "PITTY", "Wrong question. Right now there are four ways out of this tent and one of them is the floor."),
            line("n3", "LENNY", "I don't... I'm in a hospital?"),
            line("n4", "PITTY", "You're in a body that is lying on a cot in a tent in a storm. Somebody took your chart. Sit up slowly. Left arm first."),
            line("n5", "LENNY", "I know that voice. I don't know where from."),
            line("n6", "PITTY", "You'll remember in a minute. Then you'll wish you hadn't. Get up. The generator is going to fail before midnight and this canvas will not stop anything."),
        ],
    },
    "ch01_gate": {
        "id": "ch01_gate",
        "speaker_default": "PITTY",
        "priority": 5,
        "nodes": [
            line("start", "PITTY", "Two men on the gate. One of them is paid to look at the fence, the other is paid to look at the tents. Go between them."),
            line("n1", "LENNY", "I can't just walk past armed men."),
            line("n2", "PITTY", "You can. Slow steps, no light, keep the ambulance between you and the floods. If they look, freeze at the shoulder. Don't crouch. Crouching reads as guilty."),
            line("n3", "LENNY", "Why do you know that?"),
            line("n4", "PITTY", "Because I have done it. Three time zones from here. Start walking."),
        ],
    },
    "ch01_after_entry": {
        "id": "ch01_after_entry",
        "speaker_default": "PITTY",
        "priority": 4,
        "nodes": [
            line("start", "LENNY", "There's nobody at reception. The telephones are off the hook."),
            line("n1", "PITTY", "Telephones are useless. Find the archive before the gate detail seals the building."),
            line("n2", "LENNY", "I need to know what happened in Ward B."),
            line("n3", "PITTY", "You need the paperwork, not the ward. Paper tells you who signed. The ward only tells you who screamed."),
        ],
    },
    "ch02_blackout": {
        "id": "ch02_blackout",
        "speaker_default": "PITTY",
        "priority": 10,
        "nodes": [
            line("start", "LENNY", "I was... I'm in the drain. Why am I in the drain?"),
            line("n1", "PITTY", "You were about to be found. Now you are not."),
            line("n2", "LENNY", "There are two guards behind me. They were standing."),
            line("n3", "PITTY", "They are sitting. Don't look at them. Keep moving."),
            line("n4", "LENNY", "What did you do? I lost time. I lost, I don't know, forty seconds."),
            line("n5", "PITTY", "You froze. I moved. That's all."),
            line("n6", "LENNY", "That is not all."),
            line("n7", "PITTY", "No. It isn't. But you have a choice to make and it isn't about me."),
            line(
                "choice",
                "PITTY",
                "You can ask me. Or you can keep walking and pretend the last minute belonged to you.",
                choices=[
                    choice(
                        "Ask what happened in the blackout.",
                        "a",
                        {"trust": 8, "balance": -4, "influence": 4, "flags": ["asked_about_blackout"]},
                    ),
                    choice(
                        "Say nothing. Keep walking.",
                        "b",
                        {"balance": 6, "influence": -3, "trust": -4, "flags": ["ignored_blackout"]},
                    ),
                ],
            ),
            line("a", "LENNY", "Tell me exactly what you did."),
            line("a2", "PITTY", "Guard raised his light at your face. I put your shoulder into his chest, your elbow into his radio, and your hand over his mouth until he stopped being a problem. It took nine seconds. You were not there for them."),
            line("a3", "LENNY", "That's assault. That's--"),
            line("a4", "PITTY", "That is a man who would have called it in. We are not in a courtroom. We are in a drain. Pick your feet up."),
            line("b", "PITTY", "Good. Don't ask. Just remember the sound of the water so you can pretend it was the storm."),
        ],
    },
    "ch02_invoice": {
        "id": "ch02_invoice",
        "speaker_default": "PITTY",
        "priority": 6,
        "nodes": [
            line("start", "LENNY", "Batch 409-B. Chen signed it out. He knew it wasn't cleared."),
            line("n1", "PITTY", "He signed a form. Somebody else filled the crate. Keep both names."),
            line("n2", "LENNY", "You sound like you've done this before."),
            line("n3", "PITTY", "I have watched a man sign a piece of paper that sent a family into a hallway. He didn't feel a thing until the report was written. The paper is where the feeling lives."),
        ],
    },
    "ch03_archive_revelation": {
        "id": "ch03_archive_revelation",
        "speaker_default": "PITTY",
        "priority": 10,
        "nodes": [
            line("start", "LENNY", "The application. I said I volunteered for the science."),
            line("n1", "PITTY", "You said it in writing. That is the part that bothers you."),
            line("n2", "LENNY", "I volunteered because I couldn't stand being the man outside the experiment."),
            line("n3", "PITTY", "You volunteered because you were a coward with a conscience. It's a common combination. It is also why you are still alive."),
            line("n4", "LENNY", "Don't do that. Don't make it sound like a strategy."),
            line(
                "choice",
                "PITTY",
                "Then say it plainly. To me. There is nobody else in this corridor.",
                choices=[
                    choice(
                        "Admit it: I ran from what I did.",
                        "a",
                        {
                            "balance": 12,
                            "influence": -6,
                            "trust": 6,
                            "flags": ["admitted_cowardice", "accepted_responsibility"],
                        },
                    ),
                    choice(
                        "It was a procedural decision. Nothing more.",
                        "b",
                        {
                            "balance": -8,
                            "influence": 8,
                            "trust": -3,
                            "flags": ["denied_cowardice"],
                        },
                    ),
                ],
            ),
            line("a", "PITTY", "Good. That cost you something. Hold onto the cost."),
            line("a2", "PITTY", "Now go and find the protocol. When you read it, remember it was written by the same man who just admitted that."),
            line("b", "PITTY", "Fine. We'll call it a procedure. Procedures don't have widows."),
            line("b2", "PITTY", "Go read the protocol. It won't agree with you."),
        ],
    },
    "ch04_matrix_truth": {
        "id": "ch04_matrix_truth",
        "speaker_default": "PITTY",
        "priority": 8,
        "nodes": [
            line("start", "LENNY", "They cut the guilt out of you. The report says it wasn't operationally relevant."),
            line("n1", "PITTY", "I know what they cut. I can feel the shape of the hole."),
            line("n2", "LENNY", "You mean you remember the family?"),
            line("n3", "PITTY", "No. That's the point. I know there were two of them. I know it was my decision. I cannot find the room, the light, the sound of it. I have the conclusion and none of the evidence."),
            line("n4", "LENNY", "That's what they did to you."),
            line("n5", "PITTY", "That's what I asked them to do. There's a difference and I'm not sure it helps."),
        ],
    },
    "ch05_trust": {
        "id": "ch05_trust",
        "speaker_default": "PITTY",
        "priority": 10,
        "nodes": [
            line("start", "PITTY", "Two guards on the gate. I can move us through them."),
            line("n1", "LENNY", "Move us. You mean take over."),
            line("n2", "PITTY", "I mean borrow the parts of you that are slow. It will take eleven seconds and you won't like the inside of it."),
            line("n3", "LENNY", "And if I say no?"),
            line("n4", "PITTY", "Then we do it your way. Slowly. With a scientist's hands. Somebody will hear something and one of us will bleed."),
            line(
                "choice",
                "PITTY",
                "Decide. They're walking.",
                choices=[
                    choice(
                        "Let him take the lead.",
                        "a",
                        {
                            "influence": 14,
                            "balance": -10,
                            "trust": 10,
                            "flags": ["trusted_pitty_quarantine"],
                            "decision": "trust_pitty_ch05",
                        },
                    ),
                    choice(
                        "We do it my way.",
                        "b",
                        {
                            "influence": -8,
                            "balance": 12,
                            "trust": -6,
                            "flags": ["refused_pitty_quarantine"],
                            "decision": "refused_pitty_ch05",
                        },
                    ),
                ],
            ),
            line("a", "PITTY", "Count to three. Breathe out on two. Don't fight the hands."),
            line("a2", "LENNY", "I can't feel my fingers."),
            line("a3", "PITTY", "That's me. You'll get them back in a minute. Keep your eyes open."),
            line("b", "PITTY", "Your way, then. Pick the dark side of the gate. If it goes wrong, do exactly what I say and hate me later."),
        ],
    },
    "ch06_original_error": {
        "id": "ch06_original_error",
        "speaker_default": "PITTY",
        "priority": 10,
        "nodes": [
            line("start", "LENNY", "It says I shortened the interval to fit a briefing. It was my signature."),
            line("n1", "PITTY", "It was your signature."),
            line("n2", "LENNY", "I spent a year telling myself it was the matrix. That the trial was already unstable."),
            line("n3", "PITTY", "And I spent a year being the reason you could say that. You needed a ghost. I was available."),
            line("n4", "LENNY", "You're not a ghost."),
            line("n5", "PITTY", "No. I'm a man who made his own decision and got it wrong. You are a man who made his own decision and got it wrong. We are the same kind of animal. That's the worst thing I can tell you."),
            line(
                "choice",
                "PITTY",
                "So. What do we do with that?",
                choices=[
                    choice(
                        "Accept it. Both of us.",
                        "a",
                        {
                            "balance": 10,
                            "trust": 12,
                            "influence": 4,
                            "flags": ["accepted_pitty_shared_failure", "accepted_responsibility"],
                            "decision": "shared_responsibility",
                        },
                    ),
                    choice(
                        "It was still my error. I'll carry it alone.",
                        "b",
                        {
                            "balance": 14,
                            "trust": -4,
                            "influence": -6,
                            "flags": ["carried_guilt_alone"],
                            "decision": "lenny_alone",
                        },
                    ),
                    choice(
                        "Then stop pretending it was ever your fault.",
                        "c",
                        {
                            "influence": 10,
                            "balance": -8,
                            "trust": -6,
                            "flags": ["blamed_pitty"],
                            "decision": "blamed_pitty",
                        },
                    ),
                ],
            ),
            line("a", "PITTY", "Then we go to the incinerator together. You talk. I watch the door."),
            line("b", "PITTY", "You can carry it. You can't carry it alone and also walk straight. Let me take the stairs."),
            line("c", "PITTY", "Careful. You're describing me as a mistake with good posture. I might believe you."),
        ],
    },
    "ch07_rizor": {
        "id": "ch07_rizor",
        "speaker_default": "RIZOR",
        "priority": 12,
        "nodes": [
            line("start", "RIZOR", "You got further than I expected. I am not being cruel. I am adjusting my model of you."),
            line("n1", "LENNY", "The incinerator is already lit. You're burning the record."),
            line("n2", "RIZOR", "I am burning the parts that cannot survive a headline. The parts that show what we learned are in the cabinet behind me. I am not a man who destroys his own work out of shame."),
            line("n3", "LENNY", "Three people died at St. Jude. A nurse held a door."),
            line("n4", "RIZOR", "I know her name. I have written it in the closure report. I wrote it myself."),
            line("n5", "LENNY", "Then put the report in the fire too."),
            line("n6", "RIZOR", "If I do, the only story left is the one the county writes. Which will be that a psychiatric hospital poisoned its patients and a scientist ran. Is that the truth you want?"),
            line(
                "choice",
                "RIZOR",
                "You have something in your hands. Say what it is.",
                choices=[
                    choice(
                        "The complete archive. Every document.",
                        "a",
                        {
                            "flags": ["showed_rizor_evidence"],
                            "decision": "rizer_evidence",
                            "balance": 6,
                        },
                    ),
                    choice(
                        "Your signature on 409-B.",
                        "b",
                        {
                            "flags": ["threatened_rizor"],
                            "decision": "rizer_threat",
                            "influence": 6,
                            "balance": -4,
                        },
                    ),
                    choice(
                        "Nothing. I'm here to stop the burn.",
                        "c",
                        {
                            "flags": ["refused_rizor_deal"],
                            "decision": "rizer_refused",
                            "balance": 8,
                            "trust": 4,
                        },
                    ),
                ],
            ),
            line("a", "RIZOR", "Then you have more than I do. That is not a compliment. It is a problem of custody."),
            line("a2", "RIZOR", "Give it to the county and everything I feared happens. Give it to me and I will make it disappear properly. There is no third box, Kessler. There never is."),
            line("b", "RIZOR", "Yes. It is. And it is a signature on a supply form, not an order to poison a ward. You know the difference. You have spent a year pretending you don't."),
            line("c", "RIZOR", "Then we are both standing in a burning building with our hands out. Fine. I can respect that more than a deal."),
        ],
    },
    "ch07_chen": {
        "id": "ch07_chen",
        "speaker_default": "CHEN",
        "priority": 12,
        "nodes": [
            line("start", "CHEN", "I wondered which door you'd come through. The north one. Of course."),
            line("n1", "LENNY", "You signed the invoice."),
            line("n2", "CHEN", "I signed the invoice. I also kept you a person for eleven days longer than the schedule allowed."),
            line("n3", "LENNY", "Why?"),
            line("n4", "CHEN", "Because you asked me what day it was and you meant it. The subject before you stopped asking questions on day nine."),
            line("n5", "CHEN", "There is a tape. The donor verification. Rizor thinks it was destroyed with the rest. I will give you the recorder if you give me your word that the record leaves this building."),
            line(
                "choice",
                "CHEN",
                "Your word. Not a signature. Signatures are how we got here.",
                choices=[
                    choice(
                        "You have my word. The record leaves.",
                        "a",
                        {
                            "trust": 8,
                            "balance": 6,
                            "flags": ["chen_trust_given", "has_donor_tape"],
                            "decision": "chen_deal",
                        },
                    ),
                    choice(
                        "I can't promise where it goes.",
                        "b",
                        {
                            "trust": -4,
                            "balance": 4,
                            "flags": ["chen_truth_refused"],
                            "decision": "chen_refused",
                        },
                    ),
                ],
            ),
            line("a", "CHEN", "Then take it. And Kessler - the tape has my voice on it. I was in the room for the interview. I am not asking you to cut that out. I am telling you it's there."),
            line("b", "CHEN", "At least you didn't lie. Take the recorder anyway. Let someone who isn't me decide what it's worth."),
        ],
    },
    "ch08_pitty_last": {
        "id": "ch08_pitty_last",
        "speaker_default": "PITTY",
        "priority": 14,
        "nodes": [
            line("start", "PITTY", "The archive is going into the fire in nine minutes. The county is outside. Rizor is inside. And you are standing in a corridor deciding who you are."),
            line("n1", "LENNY", "I'm deciding what to do."),
            line("n2", "PITTY", "No. That's the lie you tell when you're tired. The doing is easy. The who is the hard part."),
            line("n3", "LENNY", "You told me I don't get to be one person again."),
            line("n4", "PITTY", "I was being hopeful. One person is a small thing to be. Two people who can't tell where they end is worse. There is a third option and it is not comfortable."),
            line("n5", "LENNY", "What is it?"),
            line("n6", "PITTY", "You keep deciding. I keep checking the exits. We stop pretending that's the same as being whole. We stop pretending it isn't."),
        ],
    },
    "ch08_final_choice": {
        "id": "ch08_final_choice",
        "speaker_default": "LENNY",
        "priority": 20,
        "nodes": [
            line("start", "LENNY", "The incinerator is open. The boxes are stacked by the hopper. Rizor is watching me from the door."),
            line("n1", "PITTY", "Whatever you choose, choose it in your own voice. I'll be here."),
            line(
                "choice",
                "LENNY",
                "The lever is cold. The record is heavier than it looks.",
                choices=[
                    choice(
                        "Save the record. Keep my name on it.",
                        "a",
                        {
                            "decision": "final_choice_lenny",
                            "balance": 10,
                            "influence": -6,
                            "flags": ["final_kept_self"],
                        },
                    ),
                    choice(
                        "Let him decide. He's better at this.",
                        "b",
                        {
                            "decision": "final_choice_pitty",
                            "influence": 16,
                            "balance": -12,
                            "flags": ["final_gave_control"],
                        },
                    ),
                    choice(
                        "We decide together. Both names on the record.",
                        "c",
                        {
                            "decision": "final_choice_mercer",
                            "trust": 12,
                            "balance": 4,
                            "influence": 4,
                            "flags": ["final_compromise"],
                        },
                    ),
                ],
            ),
            line("a", "LENNY", "I pull the lever. The record survives. My hand is the only one on it."),
            line("b", "PITTY", "Step back. I'll do the rest."),
            line("c", "LENNY", "You take the north stack. I take the rest. We carry it out together and we both sign for it."),
        ],
    },
}

PITTY_LINES = [
    # tag, text, once, min_chapter, max_chapter, weight
    ("first_document", "Paper is the only honest thing in this building. Everyone lies out loud. Nobody likes to lie in ink.", True, 1, 8, 2),
    ("first_document", "Read it twice. The second time you'll notice what the author was afraid of.", False, 1, 8, 1),
    ("nurse_note", "She stayed. Remember that. When this is over, someone will try to make it a story about a drug. It is a story about a woman who stayed.", True, 1, 8, 2),
    ("lenny_file", "No chart. No name. That's not an accident, that's filing. Somebody decided you were a temporary object.", True, 1, 8, 2),
    ("transfer_memo", "They covered the sign instead of taking it down. That's how you know it's a lie with a budget.", True, 1, 8, 1),
    ("gate_log", "Voss was on the gate. He's still on the gate. He's the only one on this site who has been honest all night.", False, 1, 2, 1),
    ("work_order", "Water in the trench. Hold that thought. Buildings kill more people than men do.", True, 1, 8, 2),
    ("invoice_clue", "There it is. A signature. Not an order, not a manifesto. A signature on a transfer form. That's how most of it happens.", True, 2, 8, 3),
    ("rizor_order", "He wrote rules of engagement for a hospital. Count them. Five rules and not one of them mentions a patient.", True, 2, 8, 2),
    ("pitty_identity", "That's a strange feeling. Reading your own file from the outside.", True, 2, 8, 3),
    ("protocol", "This is the part where you want to say it was all a mistake. Read the third stage again. They knew.", True, 3, 8, 2),
    ("lenny_application", "You answered question fourteen with a lie and question fifteen with the truth. I can work with that.", True, 3, 8, 3),
    ("chen_memo", "Chen kept you human against the schedule. Remember that when he's standing between you and the door.", True, 3, 8, 2),
    ("rizor_plan", "He's not trying to erase you. He's trying to erase the part of the record that makes the rest of it meaningless.", True, 3, 8, 2),
    ("pitty_history", "They cut my guilt out and called it irrelevant. Then they gave me to a man who has nothing but guilt. Someone in that office had a sense of humour.", True, 4, 8, 3),
    ("trial_0412", "Eight minutes. You changed a number and a man stopped being a person. Don't tell me it was the matrix.", True, 4, 8, 3),
    ("lenny_letter", "An unsent letter is a confession that couldn't find a stamp. I've got one of those too.", True, 4, 8, 2),
    ("matrix_map", "Point zero two. That's all the past I got. And you keep asking me to remember a family.", True, 4, 8, 2),
    ("purge_order", "He's going to burn it. We should be moving, not reading.", True, 5, 8, 3),
    ("blockade", "Nine men and one bad light. Walk through the dark part. It's always the dark part.", True, 5, 8, 1),
    ("roster", "Triple rate for the archive escort. Nobody asked what they were carrying. That is what money is for.", True, 5, 8, 1),
    ("original_error", "There it is. In your handwriting. I told you the paper is where the feeling lives.", True, 6, 8, 3),
    ("pitty_failure", "Two people. A lamp. My decision. They didn't put that in the donation. They put the silence in, and the silence is what you're hearing.", True, 6, 8, 3),
    ("blurring", "You answered in my cadence for nine seconds. I was not steering. I was just the nearest voice.", True, 6, 8, 3),
    ("rizor_motive", "He thinks he's protecting the meaning. He's protecting the paperwork that proves he was right once.", True, 7, 8, 2),
    ("incinerator", "North hopper is the only open one. Gas line is on the east wall. Don't touch the emergency stop.", True, 7, 8, 2),
    ("chen_confession", "He wants the record complete. So do I, and I'm not a good man. Figure out what that means for you.", True, 7, 8, 2),
    ("final_report", "They named a syndrome after a city instead of a man. That is how you get out from under it.", True, 8, 8, 3),
    ("lenny_reflection", "You wrote 'things I don't know' and then you wrote that the record stays. That is the most honest page in this archive.", True, 8, 8, 2),
    ("pitty_last", "That's me. Word for word. I don't like how it looks written down.", True, 8, 8, 2),
    # Gameplay reactions
    ("spotted", "He saw you. Don't run in a straight line. Break the sightline and go dark.", False, 1, 8, 4),
    ("spotted", "Hunting: when somebody raises a light at your face, move, don't freeze.", False, 1, 8, 2),
    ("lost", "He lost you. He'll sweep the rooms. Get behind the sweep, not in front of it.", False, 1, 8, 3),
    ("lost", "Three minutes. Stay low. Your breathing is louder than his radio.", False, 1, 8, 2),
    ("takedown", "Clean. Don't look at him. Look at the door.", False, 1, 8, 3),
    ("takedown", "He's down, not dead. He'll wake up angry. Move.", False, 1, 8, 2),
    ("hiding", "Breathe slow. If he opens this door, I go first.", False, 1, 8, 3),
    ("low_stamina", "Stop. Hands on knees. Ten seconds is better than a heart attack.", False, 1, 8, 3),
    ("low_stamina", "You're shaking. That's not fear any more, that's glucose. Sit down before you fall down.", False, 1, 8, 2),
    ("dark", "Dark is fine. Dark is better than fine.", False, 1, 8, 1),
    ("noise", "What was that? ...Nothing. Keep moving, but keep your feet softer.", False, 1, 8, 2),
    ("door_locked", "It's locked. There's a panel. Panels always have a room behind them.", False, 1, 8, 2),
    ("breaker", "Good. Their lights are my lights now.", False, 2, 8, 2),
    ("objective_complete", "One thing at a time. We are still inside.", False, 1, 8, 1),
    ("detection_high", "He's close. Put a wall between you and the light. Now.", False, 1, 8, 3),
    ("chapter_start", "New room, same rules. Count the exits.", False, 2, 8, 2),
    ("found_item", "Take it. A tool is a promise you make to yourself.", False, 1, 8, 1),
    ("blackout_control", "Don't ask. Move.", False, 2, 2, 3),
    ("patient", "That one in the corridor isn't dangerous. He's just lost. Keep your light out of his eyes.", False, 1, 3, 2),
    ("storm", "The storm is not on their side. The storm is just weather.", False, 1, 8, 1),
    ("death", "No. Get up. This is not how a person ends. Get up.", False, 1, 8, 3),
]

CHAPTERS = {
    "chapters": [
        {
            "number": 1,
            "title": "SORTING POINT",
            "subtitle": "St. Jude Asylum",
            "date": "22 OCT 2006",
            "opening_dialogue": "ch01_wakeup",
            "summary": "Lenny wakes in an overflow tent during a storm. The asylum is in crisis, the gates are held by private security, and a voice he cannot place starts telling him where to put his feet.",
            "levels": ["ch01_yard", "ch01_intake", "ch01_escape"],
        },
        {
            "number": 2,
            "title": "DRAINS AND INDUSTRIAL DISTRICT",
            "subtitle": "Mercer City / Sector 4",
            "date": "23 OCT 2006",
            "opening_dialogue": "ch01_gate",
            "summary": "The perimeter is sealed under a quarantine order. To leave Sector 4, Lenny has to cross the freight yard, the storm drain, and a security post that is thinner than it pretends.",
            "levels": ["ch02_industrial", "ch02_dispatch"],
        },
        {
            "number": 3,
            "title": "THE OST ARCUES ARCHIVE",
            "subtitle": "Ost Arcues / East Wing",
            "date": "24 OCT 2006",
            "opening_dialogue": "ch03_archive_revelation",
            "summary": "The archive holds the original ViJuda protocol. It also holds Lenny's own application, and the reason he wanted to be inside the experiment instead of explaining it.",
            "levels": ["ch03_arcues"],
        },
        {
            "number": 4,
            "title": "PROJECT VIJUDA",
            "subtitle": "Ost Arcues / Sealed Stack",
            "date": "24 OCT 2006",
            "opening_dialogue": "ch04_matrix_truth",
            "summary": "Behind the sealed door is the donor material, the trial logs and the shape of the thing Lenny is carrying.",
            "levels": ["ch04_vijuda"],
        },
        {
            "number": 5,
            "title": "THE QUARANTINE",
            "subtitle": "Mercer City / Perimeter",
            "date": "25 OCT 2006",
            "opening_dialogue": "ch05_trust",
            "summary": "Rizor is going to destroy the archive before the review can reach it. The blockade is tightening, and Pitty wants the body.",
            "levels": ["ch05_quarantine"],
        },
        {
            "number": 6,
            "title": "THE ORIGINAL ERROR",
            "subtitle": "Ost Arcues / Trial Ward",
            "date": "25 OCT 2006",
            "opening_dialogue": "ch06_original_error",
            "summary": "The trial ward is still powered. The observation room still has Lenny's handwriting on the schedule board. Pitty's own failure is filed three boxes away.",
            "levels": ["ch06_trial_ward"],
        },
        {
            "number": 7,
            "title": "RIZOR'S DECISION",
            "subtitle": "Ost Arcues / Curator's Office",
            "date": "26 OCT 2006",
            "opening_dialogue": "ch07_rizor",
            "summary": "The incinerator is lit. Rizor is inside with the closure report, and Chen is waiting with a tape recorder and a request that cannot be signed.",
            "levels": ["ch07_rizor"],
        },
        {
            "number": 8,
            "title": "MERCER SYNDROME",
            "subtitle": "Ost Arcues / Annex B",
            "date": "26 OCT 2006",
            "opening_dialogue": "ch08_pitty_last",
            "summary": "One corridor, one incinerator, one decision that is not a button. The record survives or it does not. Lenny decides who is holding the lever.",
            "levels": ["ch08_mercer"],
        },
    ]
}

ENDINGS = {
    "endings": [
        {
            "id": "LENNY",
            "number": 1,
            "title": "LENNY",
            "subtitle": "Ending 01 - The Name on the Record",
            "requirements": "Identity balance high, Pitty's control limited, evidence preserved.",
            "paragraphs": [
                "The boxes come out of the annex in a wheelbarrow, then in a laundry cart, then in my arms. Rizor watches from the door and does not stop me. Chen holds the north hopper shut with his shoulder for eleven minutes while I carry the last of it past him.",
                "The county arrives at 06:20 and finds a scientist sitting on a wet kerb with nineteen boxes of paper and a sample case, and a private security contractor who has already decided that he was never here. Voss signs a statement. He looks at me once, and it is not pity. It is recognition.",
                "The hearing takes nine months. I am named in the closure report, in the incident review, and in the invoice line that should never have existed. I do not defend the interval. I describe it. There is a difference between being ruined and being accurate, and I have finally found the second one.",
                "Pitty is still here. He does not take over in the courtroom. He stands behind my sentences and improves the endings of them, and every time he does I stop, and I say the sentence again in my own voice, badly.",
                "The syndrome is in the literature now. Two names for it, actually. The one Rizor chose, and the one the patients at St. Jude use, which is not printable. I am not cured. I am accounted for.",
                "Some nights I wake up counting exits. Three in this room. Four if I count the window. I get up, I check the window, I go back to bed.",
                "It is not peace. It is a name on a record, and it holds.",
            ],
        },
        {
            "id": "PITTY",
            "number": 2,
            "title": "PITTY",
            "subtitle": "Ending 02 - The Useful Part",
            "requirements": "Pitty's influence dominant, Lenny's identity balance eroded.",
            "paragraphs": [
                "Step back. I'll do the rest.",
                "The lever is not heavy. The doors are not locked from this side. The county men at the perimeter have a radio channel that is not encrypted and a supervisor who is asleep in a car. It takes four minutes. Nobody is hurt. That is the part I would like on the record, if there were going to be a record.",
                "The archive burns clean and I walk out through the loading dock with the sample case under my arm. The man whose body this is watches from somewhere behind the eyes. He does not argue. He stopped arguing three corridors ago.",
                "Rizor sees it happen. He does not shout. He stands in the doorway of his office with the closure report in his hand and says, very quietly, 'So it was worth something.' I tell him it was worth a building. He nods, like a man accepting a diagnosis.",
                "In the morning the storm has gone and the city is full of people who will never know any of this. I buy coffee with money from a wallet I do not remember taking. The woman at the counter asks if I am all right. I say yes. The voice that answers is not his and it is not mine; it is the one we use now.",
                "There is no Lenny at the wheel and no Pitty in the passenger seat. There is a set of habits that is very good at doors, wearing a scientist's coat, and it is going to keep going because stopping is not something it was built for.",
                "Sometimes, in a corridor, I catch the shape of him in a window. He is tired. He is asking where the storm is.",
                "I do not answer. I check the exits.",
            ],
        },
        {
            "id": "MERCER",
            "number": 3,
            "title": "MERCER SYNDROME",
            "subtitle": "Ending 03 - Two Names on the Record",
            "requirements": "Balance and influence reconciled, Pitty's trust earned, evidence preserved.",
            "paragraphs": [
                "We take the north stack together. I carry the boxes. He tells me which door to use.",
                "It should not work. That is the first thing I write down afterwards, in the statement, in my own handwriting, because a statement is the only place where the sentence can be checked. Two people cannot share one set of hands. They can share the deciding, badly, with a lot of arguing.",
                "The county takes the archive into evidence at 07:05. Chen gives them the tape. Rizor gives them the closure report and then asks, in front of two deputies, whether he can add a page. They let him. He writes for forty minutes and does not look up.",
                "The review names the program, the batch, the interval and the briefing. It names me. It names Pitty in a footnote, as 'donor material', which is the coldest phrase in the English language and the most accurate one available.",
                "I am not cleared. I am not imprisoned. I am attached to a file, and once a year I sit in a room and answer the same nine questions, and every year the ninth one changes slightly, and I answer it differently, because I have changed.",
                "He is still here. He checks the exits. I talk to the people. When we disagree, we lose time; when we agree, the room gets very quiet and neither of us is certain who spoke first.",
                "The syndrome has no cure and no name for the state we are in. Two habits, arguing, in one body, keeping each other honest. It is not peace either. It is something the closure report could not file: a person, plural, who decided to stay.",
            ],
        },
    ]
}

# Pitty line IDs are generated for stable references from code and docs.
LINES = []
used = {}
for tag, text, once, min_chapter, max_chapter, weight in PITTY_LINES:
    used[tag] = used.get(tag, 0) + 1
    LINES.append(
        {
            "id": "%s_%02d" % (tag, used[tag]),
            "tag": tag,
            "text": text,
            "once": once,
            "min_chapter": min_chapter,
            "max_chapter": max_chapter,
            "weight": weight,
        }
    )


def main():
    write("data/dialogue/dialogues.json", {"dialogues": DIALOGUES})
    write("data/dialogue/pitty_lines.json", {"lines": LINES})
    write("data/story/chapters.json", CHAPTERS)
    write("data/story/endings.json", ENDINGS)
    print("dialogues: %d, pitty lines: %d, chapters: %d, endings: %d" % (
        len(DIALOGUES), len(LINES), len(CHAPTERS["chapters"]), len(ENDINGS["endings"])
    ))


if __name__ == "__main__":
    main()
