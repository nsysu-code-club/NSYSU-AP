import 'dart:math';

typedef NsysuHomeMessage = ({String zhHant, String en, String ja});

extension NsysuHomeMessageLocalization on NsysuHomeMessage {
  String forLanguage(String languageCode) => switch (languageCode) {
    'en' => en,
    'ja' => ja,
    _ => zhHant,
  };
}

/// Picks a home message for the current time in Taiwan (UTC+8).
NsysuHomeMessage? pickNsysuHomeMessage(DateTime instant) {
  final DateTime taiwan = instant.toUtc().add(const Duration(hours: 8));
  final int minute = taiwan.hour * 60 + taiwan.minute;
  final List<NsysuHomeMessage> pool = switch (minute) {
    >= 300 && < 480 => _dawn,
    >= 480 && < 690 => _morning,
    >= 690 && < 810 => _lunch,
    >= 810 && < 1020 => _afternoon,
    >= 1020 && < 1320 => _evening,
    _ => _lateNight,
  };
  return pool.isEmpty ? null : pool[_random.nextInt(pool.length)];
}

final Random _random = Random();

// 05:00–07:59｜清晨與早八
const List<NsysuHomeMessage> _dawn = <NsysuHomeMessage>[
  (zhHant: '早啊，中山人！', en: 'Morning, NSYSU!', ja: 'おはよう、中山大のみんな！'),
  (
    zhHant: '西子灣醒了，你呢？',
    en: 'Sizihwan is awake. Are you?',
    ja: '西子湾はもうお目覚め。そっちはどう？',
  ),
  (
    zhHant: '早八見，棉被掰。',
    en: 'See you at eight. Bye, blanket.',
    ja: 'じゃあ８時の授業で。布団、またね。',
  ),
  (
    zhHant: '眼睛開一半也算起床。',
    en: 'Half-open eyes still count as getting up.',
    ja: '目が半分開いたら、起きたことにしよう。',
  ),
  (
    zhHant: '早餐和點名，至少趕上一個。',
    en: 'Breakfast or roll call. Make it to one, at least.',
    ja: '朝ごはんか出席確認、せめてどっちかには間に合おう。',
  ),
  (
    zhHant: '課表醒得比你早。',
    en: 'Your timetable woke up before you did.',
    ja: '時間割はひと足先に起きてるよ。',
  ),
  (
    zhHant: '早八前，先找教室。',
    en: 'Find the room before your eight o’clock.',
    ja: '８時の授業、まずは教室を確認。',
  ),
  (
    zhHant: '現在起床，還有機會慢慢走。',
    en: 'Get up now and you can still walk at your own pace.',
    ja: '今起きれば、まだゆっくり歩いていける。',
  ),
  (
    zhHant: '睡意留在枕頭上。',
    en: 'Leave the sleepiness on your pillow.',
    ja: '眠気は枕に置いていこう。',
  ),
  (
    zhHant: '已經出門？值得一份蛋餅。',
    en: 'Already out the door? You’ve earned an egg pancake.',
    ja: 'もう出かけた？ごほうびに蛋餅だね。',
  ),
  (
    zhHant: '鬧鐘下班，你準備上課。',
    en: 'Your alarm clock is off duty. Class is up next.',
    ja: '目覚ましはお役御免。こっちは授業の支度。',
  ),
  (
    zhHant: '今天的坡，一步一步來。',
    en: 'Take today’s hills one step at a time.',
    ja: '今日の坂も、一歩ずつ。',
  ),
  (
    zhHant: '恭喜離開棉被的勢力範圍。',
    en: 'Congrats on escaping the blanket’s grip.',
    ja: '布団の支配から脱出、おめでとう。',
  ),
  (
    zhHant: '先吃早餐，等等再當認真的人。',
    en: 'Breakfast first. Get serious later.',
    ja: 'まず朝ごはん。真面目になるのはそれから。',
  ),
  (
    zhHant: '第一口咖啡，敬早八。',
    en: 'Here’s to the 8 a.m. class, one sip at a time.',
    ja: 'コーヒーのひと口目は、８時の授業に乾杯。',
  ),
  (
    zhHant: '中山開機中，你也慢慢來。',
    en: 'Campus is still booting up. Take your time.',
    ja: '中山大も起動中。こっちもぼちぼちいこう。',
  ),
  (
    zhHant: '出門前，跟課表對一下暗號。',
    en: 'Check your timetable before you head out.',
    ja: '出かける前に、時間割と答え合わせ。',
  ),
  (
    zhHant: '沒有早八？恭喜你賺到早上。',
    en: 'No 8 a.m. class? Your morning is yours.',
    ja: '８時の授業なし？朝の時間が丸ごとおまけだね。',
  ),
  (
    zhHant: '早餐袋和書包，都拿好了嗎？',
    en: 'Got your breakfast and your backpack?',
    ja: '朝ごはんとリュック、どっちも持った？',
  ),
  (
    zhHant: '睡眼惺忪也能準時抵達。',
    en: 'You can be half asleep and still make it on time.',
    ja: '寝ぼけ顔でも、時間どおりに着けるよ。',
  ),
  (
    zhHant: '今天從睡醒開始。',
    en: 'Today starts with waking up.',
    ja: '今日のスタートは、目を覚ますところから。',
  ),
  (
    zhHant: '今天從走進教室開始。',
    en: 'Today starts when you walk into class.',
    ja: '教室に入ったら、今日が始まる。',
  ),
  (
    zhHant: '走到一半才清醒，也很合理。',
    en: 'Waking up halfway to class is perfectly reasonable.',
    ja: '歩いてる途中で目が覚める。そんな朝もあるよ。',
  ),
  (
    zhHant: '早八的你，比昨天想像中可靠。',
    en: 'You’re better at making it to 8 a.m. than you thought last night.',
    ja: '８時の授業に行く君、昨日思ってたより頼もしい。',
  ),
  (
    zhHant: '先喝口水，再面對課表。',
    en: 'Take a sip of water before you face your timetable.',
    ja: 'まずお水をひと口。それから時間割。',
  ),
  (
    zhHant: '醒了就很棒，剩下慢慢來。',
    en: 'You’re up. The rest can wait a minute.',
    ja: '起きただけで上出来。あとはゆっくり。',
  ),
];

// 08:00–11:29｜上午
const List<NsysuHomeMessage> _morning = <NsysuHomeMessage>[
  (
    zhHant: '上午好，教室見！',
    en: 'Good morning! See you in class.',
    ja: 'おはよう。教室で会おう！',
  ),
  (
    zhHant: '還在找教室？先看看樓層。',
    en: 'Still looking for the room? Check the floor number.',
    ja: '教室を探してる？まずは何階か確認。',
  ),
  (
    zhHant: '中山的坡，會讓你記得帶水。',
    en: 'The hills at NSYSU will remind you to bring water.',
    ja: '中山大の坂を思い出すと、水筒にも手が伸びる。',
  ),
  (
    zhHant: '上課鐘響以前，還有一口咖啡。',
    en: 'There’s time for one last sip before class.',
    ja: 'チャイムまで、コーヒーあとひと口。',
  ),
  (
    zhHant: '認得路了，下次就能晚兩分鐘出門。',
    en: 'Now that you know the way, leave two minutes later next time.',
    ja: '道を覚えたし、次は２分遅く出られるね。',
  ),
  (
    zhHant: '今天的第一個「原來如此」出現了嗎？',
    en: 'Had your first aha moment today?',
    ja: '今日最初の「なるほど」は、もうあった？',
  ),
  (
    zhHant: '教室有插座的位子，永遠比想像中搶手。',
    en: 'Seats near outlets always go faster than you’d think.',
    ja: 'コンセントのある席は、いつだって争奪戦。',
  ),
  (
    zhHant: '換教室前，桌上的水壺記得拿。',
    en: 'Changing rooms? Grab the water bottle on your desk.',
    ja: '教室を移る前に、机の水筒を忘れずに。',
  ),
  (
    zhHant: '上午過半，午餐可以開始提名了。',
    en: 'Halfway through the morning. Any lunch nominations?',
    ja: '午前も折り返し。そろそろお昼の候補を出そう。',
  ),
  (
    zhHant: '教室冷氣和外頭的太陽，各有各的脾氣。',
    en: 'The classroom AC and the sun outside both have a mind of their own.',
    ja: '教室の冷房も外の日差しも、なかなか手加減しない。',
  ),
  (
    zhHant: '上午的課，一堂一堂收好。',
    en: 'Take the morning one class at a time.',
    ja: '午前の授業、ひとコマずつ片づけよう。',
  ),
];

// 11:30–13:29｜午休
const List<NsysuHomeMessage> _lunch = <NsysuHomeMessage>[
  (
    zhHant: '午安，中山人！吃了沒？',
    en: 'Hey, NSYSU! Had lunch yet?',
    ja: 'こんにちは、中山大のみんな！お昼はもう食べた？',
  ),
  (
    zhHant: '下課第一件事，揪人吃飯。',
    en: 'Class is over. Round up your lunch crew.',
    ja: '授業が終わったら、まずはお昼に誘おう。',
  ),
  (
    zhHant: '中午先照顧肚子，下午再照顧進度。',
    en: 'Feed yourself at noon. Get back to work this afternoon.',
    ja: 'お昼はお腹優先。午後に進み具合を考えよう。',
  ),
  (
    zhHant: '學餐還是出校門？看下一堂在哪。',
    en: 'Campus cafeteria or off campus? Check where your next class is.',
    ja: '学食にする？外に出る？次の教室で決めよう。',
  ),
  (
    zhHant: '便當打開，筆電闔上。',
    en: 'Open the lunchbox. Close the laptop.',
    ja: 'お弁当を開けて、ノートPCは閉じよう。',
  ),
  (
    zhHant: '說「都可以」的人，今天負責點餐。',
    en: 'Whoever says “anything is fine” gets to order today.',
    ja: '「何でもいい」って言った人、今日は注文係ね。',
  ),
  (
    zhHant: '現在吃，等等才有力氣走坡。',
    en: 'Eat now. You’ll need the energy for the hills later.',
    ja: '今のうちに食べて、坂を上る元気をつけよう。',
  ),
  (
    zhHant: '午餐時間，群組終於有人回了。',
    en: 'It’s lunchtime. Someone finally replied in the group chat.',
    ja: 'お昼休み、グループチャットにやっと返信が来た。',
  ),
  (
    zhHant: '午休睡十分鐘，也算有睡。',
    en: 'A ten-minute lunch nap still counts.',
    ja: '昼休みに10分うとうと。それも立派な昼寝。',
  ),
  (
    zhHant: '下午第一堂在幾點？查完就放心吃。',
    en: 'When’s your first class this afternoon? Check, then enjoy lunch.',
    ja: '午後の１コマ目は何時？確認してからゆっくり食べよう。',
  ),
  (
    zhHant: '手搖要幾分糖，比選修還難選。',
    en: 'Picking a sugar level is harder than choosing an elective.',
    ja: 'ドリンクの甘さ、選択科目より決めにくい。',
  ),
  (
    zhHant: '今天最容易作答的一題：要不要加蛋？',
    en: 'Today’s easiest question: want an egg with that?',
    ja: '今日いちばん簡単な問題。卵、追加する？',
  ),
  (
    zhHant: '一起吃飯的人，到了再點。',
    en: 'Wait for your lunch crew before you order.',
    ja: '一緒に食べる人が着いてから注文しよう。',
  ),
  (
    zhHant: '找個有風的位子，慢慢吃。',
    en: 'Find a breezy seat and take your time.',
    ja: '風が通る席を見つけて、ゆっくり食べよう。',
  ),
  (
    zhHant: '午餐後想睡，柴山的猴子也懂。',
    en: 'Even the Shoushan monkeys get sleepy after lunch.',
    ja: 'お昼のあとの眠気、柴山のサルにもわかるはず。',
  ),
  (
    zhHant: '便當店那條路，走兩次就記住了。',
    en: 'Two trips and you’ll know the way to the bento shop.',
    ja: 'お弁当屋さんへの道なら、２回で覚える。',
  ),
  (
    zhHant: '午休借你一小段安靜。',
    en: 'Take a quiet moment over lunch.',
    ja: 'お昼休み、少しだけ静かな時間をどうぞ。',
  ),
  (
    zhHant: '吃完記得補水，冷氣房也會渴。',
    en: 'Have some water after lunch. AC can dry you out too.',
    ja: '食後は水分補給。冷房の部屋でも喉は渇くよ。',
  ),
  (
    zhHant: '今天的飯友，有空嗎？',
    en: 'Is your lunch buddy free today?',
    ja: '今日、一緒にお昼を食べる人は空いてる？',
  ),
  (
    zhHant: '看到空位先坐，吃什麼再說。',
    en: 'Grab a seat first. You can decide what to eat later.',
    ja: '空席を見つけたら、まず座ろう。何を食べるかはあと。',
  ),
  (
    zhHant: '中午吃飽了，下午再想辦法清醒。',
    en: 'Fill up at lunch. Figure out how to stay awake later.',
    ja: 'お昼でお腹は満タン。午後は眠気対策だね。',
  ),
];

// 13:30–16:59｜下午
const List<NsysuHomeMessage> _afternoon = <NsysuHomeMessage>[
  (zhHant: '午後好，中山人！', en: 'Good afternoon, NSYSU!', ja: 'こんにちは、中山大のみんな！'),
  (
    zhHant: '瞌睡來了？下課走一圈。',
    en: 'Getting sleepy? Take a lap after class.',
    ja: '眠くなった？休み時間にちょっと歩こう。',
  ),
  (
    zhHant: '太陽正大，換條有樹蔭的路。',
    en: 'The sun’s out in full force. Take the shady route.',
    ja: '日差しが強いね。木陰のある道を通ろう。',
  ),
  (
    zhHant: '下午的第一頁，翻開就有進度。',
    en: 'Turn one page this afternoon. That’s already progress.',
    ja: '午後はまず、１ページめくるところから。',
  ),
  (
    zhHant: '午睡醒來，記得看看下一堂在哪。',
    en: 'Up from your nap? Check where your next class is.',
    ja: '昼寝から起きたら、次の教室を確認しよう。',
  ),
  (
    zhHant: '走累了，就在樹下站一會兒。',
    en: 'Tired of walking? Take a breather under a tree.',
    ja: '歩き疲れたら、木の下でひと休み。',
  ),
  (
    zhHant: '電腦要充電，你也可以休息一下。',
    en: 'Your laptop needs a charge. You could use a break too.',
    ja: 'PCを充電するついでに、自分もひと休み。',
  ),
  (
    zhHant: '走到教室路上，買杯喝的吧。',
    en: 'Pick up a drink on the way to class.',
    ja: '教室に向かう途中で、何か飲み物を買おう。',
  ),
  (
    zhHant: '這一堂結束，離晚餐又近了一點。',
    en: 'One class closer to dinner.',
    ja: 'この授業が終われば、晩ごはんに一歩近づく。',
  ),
  (
    zhHant: '下午的陽光，讓教室看起來特別想睡。',
    en: 'Afternoon sun makes the classroom feel extra sleepy.',
    ja: '午後の日差しが入る教室、なんだか眠くなるね。',
  ),
  (
    zhHant: '寫完一段就存檔，後面的你會感謝。',
    en: 'Save when you finish a paragraph. Future you will be glad.',
    ja: '一区切り書いたら保存。あとで自分に感謝するよ。',
  ),
  (
    zhHant: '聽到「休息五分鐘」，整間教室都醒了。',
    en: '“Five-minute break” wakes up the entire room.',
    ja: '「５分休憩」のひと言で、教室じゅうが目を覚ます。',
  ),
  (
    zhHant: '投影片翻得快，筆記可以慢慢補。',
    en: 'Slides move fast. You can fill in your notes later.',
    ja: 'スライドはどんどん進むけど、ノートはあとで補えばいい。',
  ),
  (
    zhHant: '下一堂課前，把上堂的講義收一收。',
    en: 'Put away the last class’s handouts before the next one.',
    ja: '次の授業までに、さっきのプリントを片づけよう。',
  ),
  (
    zhHant: '還有精神？趁現在把小事辦掉。',
    en: 'Still got some energy? Knock out a small task.',
    ja: 'まだ元気？今のうちに小さな用事を済ませよう。',
  ),
  (
    zhHant: '今天最後一趟上坡了嗎？',
    en: 'Was that your last uphill walk today?',
    ja: '今日の上り坂、これで最後かな？',
  ),
  (
    zhHant: '早上的事告一段落，下午重新算。',
    en: 'The morning’s done. Start fresh this afternoon.',
    ja: '午前はひと段落。午後は気分を切り替えよう。',
  ),
  (
    zhHant: '今天做到這裡，已經有不少進度。',
    en: 'You’ve already made good progress today.',
    ja: '今日はここまで。もうだいぶ進んだよ。',
  ),
];

// 17:00–21:59｜傍晚與晚間
const List<NsysuHomeMessage> _evening = <NsysuHomeMessage>[
  (
    zhHant: '晚上好，今天走了不少路吧？',
    en: 'Good evening! You covered some ground today, huh?',
    ja: 'こんばんは。今日はずいぶん歩いたんじゃない？',
  ),
  (
    zhHant: '今天的課上完了嗎？',
    en: 'Done with classes for the day?',
    ja: '今日の授業はもう終わった？',
  ),
  (
    zhHant: '下課啦，晚餐見。',
    en: 'Class is out. See you at dinner.',
    ja: '授業終わり！晩ごはんで会おう。',
  ),
  (
    zhHant: '晚上有社課？先補點吃的。',
    en: 'Club meeting tonight? Grab a bite first.',
    ja: '夜にサークル？先に何か食べておこう。',
  ),
  (
    zhHant: '圖書館還亮著，要再坐一下嗎？',
    en: 'The library’s still lit. Staying a little longer?',
    ja: '図書館はまだ明るい。もう少し寄っていく？',
  ),
  (
    zhHant: '天暗了，走有燈的路回去。',
    en: 'It’s dark out. Take the well-lit way back.',
    ja: '暗くなったね。街灯のある道で帰ろう。',
  ),
  (
    zhHant: '社團群組開始熱鬧了。',
    en: 'The club group chat is warming up.',
    ja: 'サークルのグループチャットがにぎやかになってきた。',
  ),
  (
    zhHant: '同學說吃完飯再改簡報，可以。',
    en: 'Slides after dinner, your classmate says. Sounds good.',
    ja: '「ごはんのあとでスライド直そう」って？それでいこう。',
  ),
  (
    zhHant: '今天沒做完的，先留一行備註。',
    en: 'Leave yourself a quick note about what’s unfinished.',
    ja: '今日終わらなかった分は、ひと言メモしておこう。',
  ),
  (
    zhHant: '筆電收好，充電線也要帶走。',
    en: 'Laptop packed? Grab the charger too.',
    ja: 'ノートPCをしまったら、充電ケーブルも忘れずに。',
  ),
  (
    zhHant: '最後一堂結束，肩膀可以放下來了。',
    en: 'Last class is over. Let your shoulders drop.',
    ja: '最後の授業が終わったら、肩の力を抜いていい。',
  ),
  (
    zhHant: '趕完報告，記得犒賞自己一頓。',
    en: 'Finished that report? Treat yourself to a meal.',
    ja: 'レポートを仕上げたら、自分にごほうびの一食を。',
  ),
  (
    zhHant: '難得走下坡，慢慢走。',
    en: 'It’s finally downhill. Take your time.',
    ja: 'せっかくの下り坂。ゆっくり歩こう。',
  ),
  (
    zhHant: '晚餐吃完，再決定今晚要做多少。',
    en: 'Have dinner first. Then decide how much to do tonight.',
    ja: '今夜どこまでやるかは、晩ごはんのあとに決めよう。',
  ),
  (
    zhHant: '離開自習室前，確認桌上沒東西。',
    en: 'Check the desk before you leave the study room.',
    ja: '自習室を出る前に、机の上をもう一度確認。',
  ),
  (
    zhHant: '今天跑了幾棟樓？回去可以先坐下來。',
    en: 'How many buildings did you cross today? Sit down when you get back.',
    ja: '今日は何棟回った？帰ったらまず座ろう。',
  ),
  (
    zhHant: '把明天第一堂看一眼，就可以關課表了。',
    en: 'Check tomorrow’s first class, then close the timetable.',
    ja: '明日の１コマ目を確認したら、時間割は閉じていい。',
  ),
  (
    zhHant: '傍晚走出教室，眼睛終於能看遠一點。',
    en: 'Step out of class at dusk and give your eyes a view.',
    ja: '夕方の教室を出たら、ようやく遠くに目をやれる。',
  ),
  (
    zhHant: '今晚的行程，留個空位給休息。',
    en: 'Leave a little room in tonight’s plans for rest.',
    ja: '今夜の予定に、休む時間も入れておこう。',
  ),
  (
    zhHant: '下課後才發現，早上的飲料還沒喝完。',
    en: 'Class is out and you still haven’t finished that morning drink.',
    ja: '授業が終わって気づいた。朝の飲み物、まだ残ってた。',
  ),
  (
    zhHant: '教室的燈一盞盞熄了，今天收工。',
    en: 'The classroom lights are going out. Time to call it a day.',
    ja: '教室の明かりがひとつずつ消える。今日はおしまい。',
  ),
  (zhHant: '辛苦啦，中山人。', en: 'Nice work today, NSYSU.', ja: '今日もおつかれさま、中山大のみんな。'),
];

// 22:00–04:59｜深夜
const List<NsysuHomeMessage> _lateNight = <NsysuHomeMessage>[
  (
    zhHant: '中山人，還沒收工呀？',
    en: 'Still working, NSYSU?',
    ja: 'まだ作業中？そろそろおしまいにしようか。',
  ),
  (
    zhHant: '存檔了嗎？存完可以睡了。',
    en: 'Saved your work? Now you can sleep.',
    ja: '保存した？できたら、もう寝ていいよ。',
  ),
  (
    zhHant: '宿舍安靜下來了，你也休息一下。',
    en: 'The dorm’s quiet now. You can rest too.',
    ja: '寮も静かになったし、そろそろ休もう。',
  ),
  (
    zhHant: '簡報最後一頁，今天可以先留白。',
    en: 'The last slide can stay blank tonight.',
    ja: 'スライドの最後の１枚は、今夜は空欄でいい。',
  ),
  (
    zhHant: '群組還在跳，明早再回也行。',
    en: 'The group chat’s still buzzing. Reply in the morning.',
    ja: 'グループチャットはまだ動いてるけど、返信は朝でいい。',
  ),
  (
    zhHant: '先寫下卡住的地方，醒來再解。',
    en: 'Write down where you got stuck. Pick it up in the morning.',
    ja: '詰まったところをメモして、起きてから考えよう。',
  ),
  (
    zhHant: '明天的坡，交給睡飽的腿。',
    en: 'Leave tomorrow’s hills to well-rested legs.',
    ja: '明日の坂は、しっかり寝た足に任せよう。',
  ),
  (
    zhHant: '滑到課表了？看完第一堂就收手機。',
    en: 'Check your first class, then put your phone away.',
    ja: '時間割を開いた？１コマ目を見たらスマホを置こう。',
  ),
  (
    zhHant: '檔名叫「最終版」了，今晚相信它一次。',
    en: 'The filename says “final.” Believe it for tonight.',
    ja: 'ファイル名は「最終版」。今夜くらい、その名前を信じよう。',
  ),
  (
    zhHant: '寫到開始懷疑標點符號，就先休息。',
    en: 'If you’re second-guessing punctuation, take a break.',
    ja: '句読点まで気になり始めたら、ひと休みしよう。',
  ),
  (
    zhHant: '還在想明天要穿什麼？先看有沒有體育課。',
    en: 'Wondering what to wear tomorrow? Check if you have PE.',
    ja: '明日の服で迷ってる？まずは体育があるか確認。',
  ),
  (
    zhHant: '把明天要帶的東西放門口。',
    en: 'Put what you need tomorrow by the door.',
    ja: '明日持っていくものは、ドアのそばに置いておこう。',
  ),
  (
    zhHant: '筆記停在這頁，留張書籤就好。',
    en: 'Leave a bookmark where you stopped taking notes.',
    ja: 'ノートはここまで。しおりだけ挟んでおこう。',
  ),
  (
    zhHant: '宿舍的床，不需要預約。',
    en: 'Your dorm bed doesn’t need a reservation.',
    ja: '寮のベッドは予約いらず。',
  ),
  (
    zhHant: '當你開始跟電腦講道理，差不多該睡了。',
    en: 'If you’re arguing with your computer, it’s probably bedtime.',
    ja: 'パソコンに言い聞かせ始めたら、そろそろ寝どき。',
  ),
  (
    zhHant: '讀到同一行第三次？把燈關了吧。',
    en: 'Third time reading the same line? Turn off the light.',
    ja: '同じ行を読むのは３回目？もう電気を消そう。',
  ),
  (
    zhHant: '還在圖書館嗎？回去走亮一點的路。',
    en: 'Still at the library? Take a brighter route back.',
    ja: 'まだ図書館？帰りは明るい道を選ぼう。',
  ),
  (
    zhHant: '明天要用的充電線，先塞進書包。',
    en: 'Put tomorrow’s charger in your backpack now.',
    ja: '明日使う充電ケーブル、先にリュックに入れておこう。',
  ),
  (
    zhHant: '凌晨的課表很安靜，明早再見。',
    en: 'It’s quiet in the timetable at this hour. See you in the morning.',
    ja: '深夜の時間割は静か。続きは明日の朝に。',
  ),
  (
    zhHant: '看完明天第一堂，今天就翻篇。',
    en: 'Check tomorrow’s first class and call it a night.',
    ja: '明日の１コマ目を見たら、今日はここまで。',
  ),
  (
    zhHant: '有事明天說，晚安中山。',
    en: 'Tomorrow’s a good time to talk. Good night, NSYSU.',
    ja: '続きは明日。中山大のみんな、おやすみ。',
  ),
  (
    zhHant: '今天的你可以先離線了。',
    en: 'You can go offline for today.',
    ja: '今日はもうオフラインになっていいよ。',
  ),
  (
    zhHant: '手機去充電，你去睡覺。',
    en: 'Plug in your phone and get some sleep.',
    ja: 'スマホは充電、自分はおやすみ。',
  ),
  (
    zhHant: '晚安，明天校園見。',
    en: 'Good night. See you on campus tomorrow.',
    ja: 'おやすみ。また明日、キャンパスで。',
  ),
];
