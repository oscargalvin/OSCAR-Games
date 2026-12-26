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
};
