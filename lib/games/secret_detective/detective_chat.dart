/// Something a suspect says, with two things you can say back.
class Chat {
  final String line, replyA, thenA, replyB, thenB;
  const Chat(this.line, this.replyA, this.thenA, this.replyB, this.thenB);
}

/// Just for fun: chatting is free and never gives away the thief.
const Map<String, List<Chat>> kChats = {
  'crumpet': [
    Chat(
      'One simply cannot find a good cucumber sandwich these days.',
      'I like cheese ones', 'CHEESE? In MY sandwich? How exciting!',
      'What is a cucumber?', 'Oh, you poor thing. It is a crunchy green stick of water.',
    ),
    Chat(
      'Do you like my crown? It is only my THIRD best one.',
      'It is lovely!', 'I know, dear. I know.',
      'It is a bit wonky', 'It is not wonky. The ROOM is wonky.',
    ),
  ],
  'pickle': [
    Chat(
      'I have invented a machine that turns toast back into bread!',
      'Genius!', 'Thank you! It only explodes on Tuesdays.',
      'But why?', 'Hmm. In ten years nobody has ever asked me that.',
    ),
    Chat(
      'Did you know that a snail can sleep for three years?',
      'So can my dad', 'Fascinating! May I study him?',
      'Lucky snail!', 'Quite! I have only slept for nine minutes this week.',
    ),
  ],
  'bernardo': [
    Chat(
      'You look hungry! What is your favourite dinner?',
      'Pizza!', 'Ahh, a person of TASTE! With extra pizza on top?',
      'Sprouts', 'Sprouts?! Guards! GUARDS!',
    ),
    Chat(
      'My soup won a prize, you know.',
      'What for?', 'For... being the only soup in the contest.',
      'Can I try it?', 'NO! I mean... it is resting. Shhh.',
    ),
  ],
  'custard': [
    Chat(
      'I once fought a giant squid with a teaspoon!',
      'Wow! Who won?', 'We called it a draw. We still send birthday cards.',
      'I do not believe you', 'Arr. It was a small squid. And a big spoon.',
    ),
    Chat(
      'Know any good sea jokes, detective?',
      'Why did the crab blush?', 'Because the sea WEED! Har har har! My favourite!',
      'Not really', 'Never mind. You are still a good egg. A sea egg.',
    ),
  ],
  'violet': [
    Chat(
      'You may have my autograph, darling.',
      'Yes please!', 'Lovely! That will be... free. Just this once!',
      'Who are you again?', 'WHO AM I? Somebody fetch my fainting chair!',
    ),
    Chat(
      'I never leave home without glitter.',
      'Glitter is great', 'Finally! Somebody who understands ART!',
      'It gets everywhere', 'Yes! I found some in my soup, and it tasted FABULOUS.',
    ),
  ],
  'bumble': [
    Chat(
      'I have dusted everything twice, and the cat three times.',
      'Did the cat mind?', 'The cat has resigned.',
      'You missed a bit', 'I shall need to lie down. In a tidy way.',
    ),
    Chat(
      'Would you care for a cup of tea?',
      'Yes please', 'Very good. It will be ready in four to six hours.',
      'Got any fizzy pop?', 'Fizzy... POP? In a MUG? Good heavens.',
    ),
  ],
  'doodle': [
    Chat(
      'An apple a day keeps the doctor away. Which is quite rude, really.',
      'Sorry! I will stop', 'Thank you. I get ever so lonely.',
      'What about a banana?', 'Bananas are fine. We LOVE bananas.',
    ),
    Chat(
      'You have a very bad case of... detective-itis!',
      'Is it serious?', 'Very! The only cure is solving mysteries.',
      'Will I need a plaster?', 'Everybody needs a plaster. Dinosaur or unicorn?',
    ),
  ],
  'zoom': [
    Chat(
      'I ate my breakfast in four seconds today.',
      'Impressive!', 'It was a whole melon.',
      'Did you chew?', 'Chewing is for slow people.',
    ),
    Chat(
      'Want to race me to that wall?',
      'Ready, steady, GO!', 'I already won. Then I came back. Did you blink?',
      'No thanks', 'Smart. I would have won by a week.',
    ),
  ],
  'magnus': [
    Chat(
      'Think of a number. Any number!',
      'Seven', 'Is it... SEVEN? The spirits never lie!',
      'I am not telling you', 'Aha! I KNEW you were going to say that!',
    ),
    Chat(
      'Watch closely. I shall make this coin disappear!',
      'Amazing!', 'Thank you! Um. Have you seen my coin?',
      'It is up your sleeve', 'What sleeve? I see no sleeve. Goodbye, sleeve!',
    ),
  ],
  'gadget': [
    Chat(
      'My robot butler makes the beds. And then he eats them.',
      'Can you fix him?', 'I tried, dear. Now he eats the sofa as well.',
      'I want one!', 'You can have him! Please. Take him tonight.',
    ),
    Chat(
      'I knitted a jumper that can phone people.',
      'Who does it phone?', 'Other jumpers, mostly. It is very chatty.',
      'Is it warm?', 'Only when it is ringing, dear.',
    ),
  ],
  'pete': [
    Chat(
      'I once delivered a whole hippo. First class.',
      'Did it fit?', 'Not through the letterbox. We had to push.',
      'Where did it go?', 'To a very surprised lady called Joan.',
    ),
    Chat(
      'Guess how many letters are in my bag?',
      'A hundred?', 'No! Twenty-six. A to Z! Ha ha ha!',
      'The whole alphabet', 'Oh. You have heard that one before.',
    ),
  ],
  'bling': [
    Chat(
      'I had to buy a second house for all my shoes.',
      'How many shoes?', 'Nobody knows, darling. We lost count at the gold ones.',
      'Can I borrow some?', 'You may LOOK at one. Through a window.',
    ),
    Chat(
      'I only drink water that has been sung to.',
      'Which song?', 'Happy Birthday. The water loves it.',
      'Mine is from a tap', 'A TAP? How terribly brave of you.',
    ),
  ],
  'clank': [
    Chat(
      'I once rescued a dragon from a princess.',
      'The other way round?', 'No. She was terrifying. The dragon cried.',
      'Well done you!', 'Thank you. We play chess on Fridays.',
    ),
    Chat(
      'It takes me two hours to get dressed.',
      'What if you need a wee?', 'We do not talk about the wees.',
      'That is a lot of tin', 'Yes. And I get very loud when it rains.',
    ),
  ],
  'mystic': [
    Chat(
      'I see... I see... a biscuit in your future.',
      'What kind?', 'The mist is clearing... it is a custard cream!',
      'When?', 'Soon. Unless I eat it first.',
    ),
    Chat(
      'The stars say you are very clever.',
      'They are right!', 'They also say you are very modest.',
      'What else do they say?', 'Twinkle, mostly.',
    ),
  ],
  'turnip': [
    Chat(
      'My best cow can moo the alphabet.',
      'All of it?', 'She gets as far as M.',
      'I need to hear that', 'You will need a lot of time. And a hat.',
    ),
    Chat(
      'What do you call a sheep with no legs?',
      'A cloud!', 'HA! You are cleverer than you look!',
      'I give up', 'A CLOUD! Oh, I do make myself laugh.',
    ),
  ],
  'bella': [
    Chat(
      'I can stand on one toe for a whole hour.',
      'Which toe?', 'Kevin. He is the strong one.',
      'Does it hurt?', 'Only for Kevin.',
    ),
    Chat(
      'Life is better if you twirl.',
      '*does a twirl*', 'Beautiful! Though you did kick a lamp.',
      'I get dizzy', 'Me too! The trick is to fall over GRACEFULLY.',
    ),
  ],
  'major': [
    Chat(
      'In my day we walked to school through a swamp!',
      'Every day?', 'Twice on Sundays! And there was no school!',
      'Were there crocodiles?', 'One. He was the head teacher.',
    ),
    Chat(
      'I have forty-two medals, you know.',
      'What are they for?', 'Mostly marching. One is for eating a pie.',
      'They look heavy', 'They ARE. I have not stood up fast since 1974.',
    ),
  ],
  'rocky': [
    Chat(
      'MY LAST SONG WAS SO LOUD IT WOKE UP A FISH!',
      'WHAT?', 'I SAID IT WOKE UP A... oh, you are joking. Good one.',
      'Was the fish cross?', 'He plays the drums for us now.',
    ),
    Chat(
      'Want to be in my band?',
      'Yes! On guitar!', 'Sorry, all we need is somebody on triangle.',
      'I can only burp', 'Perfect! You are our new singer!',
    ),
  ],
  'judge': [
    Chat(
      'I find this room GUILTY of being too cold!',
      'Can I have a blanket?', 'Blanket... GRANTED! *bangs hammer*',
      'You are very grumpy', 'I am NOT grumpy! This is my happy face!',
    ),
    Chat(
      'My wig is three hundred years old.',
      'It looks it', 'ORDER! ...But yes. It has a mouse in it.',
      'Can I try it on?', 'You may not. The mouse is asleep.',
    ),
  ],
  'coach': [
    Chat(
      'Drop and give me ten!',
      'Ten what?', 'Ten... compliments! I have had a hard day.',
      '*does ten press-ups*', 'WOW. Nobody has ever actually done it before.',
    ),
    Chat(
      'There is no I in team!',
      'There is a ME though', 'Hang on. T, E, A, M... Well I never!',
      'There is a TEA', 'Oh lovely. Milk and two sugars please.',
    ),
  ],
};

/// What the others say about somebody. Only gossip, so it isn't evidence!
const Map<String, String> kGossip = {
  'crumpet': 'Lady Crumpet? Very posh. But have you SEEN how strong her arms are?',
  'pickle': 'Professor Pickle? Very clever. I heard him saying night-night to somebody.',
  'bernardo': 'Chef Bernardo? Funny thing. His kitchen always goes PING.',
  'custard': 'Captain Custard? He is very brave. But he will not go near the paddling pool.',
  'violet': 'Violet Sparkle? She sings so beautifully. Even with her mouth full!',
  'bumble': 'Butler Bumble? So quiet. Except for that odd tappity-tap noise at night.',
  'doodle': 'Doctor Doodle? Lovely doctor. The walls near that office are ever so colourful.',
  'zoom': 'Zoe Zoom? So fast! But she came here on the BUS.',
  'magnus': 'Magnus? He did a brilliant trick. Then he did it again. And again.',
  'gadget': 'Granny Gadget? Her robots are amazing. Why do they smell of sawdust?',
  'pete': 'Postie Pete? Very quick. Even quicker when he hears a woof!',
  'bling': 'Baroness Bling? So sparkly! But one of her diamonds bounced.',
  'clank': 'Sir Clankalot? Very brave. But I am sure I heard his sword squeak.',
  'mystic': 'Madame Mystic? She knows everything! She does stare into her lap a lot.',
  'turnip': 'Farmer Turnip? Lovely turnips. They all come with a barcode.',
  'bella': 'Bella Ballerina? So graceful! And so... muddy?',
  'major': 'Major Bristle? Fine chap. His moustache was on upside down yesterday.',
  'rocky': 'Rocky Riff? Very loud. But he was in bed by eight with a ball of wool.',
  'judge': 'Judge Grumble? Never smiles. But I heard giggling in that office.',
  'coach': 'Coach Whistle? Very sporty. There is always sugar on that whistle.',
};
