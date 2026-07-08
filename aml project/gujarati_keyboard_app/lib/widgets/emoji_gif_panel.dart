import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../providers/keyboard_provider.dart';

// ── Theme (matches keyboard palette) ───────────────────────
const Color _kBgColor = Color(0xFF1B1B1D);
const Color _kCardBg = Color(0xFF2C2C2E);
const Color _kCardBorder = Color(0xFF3A3A3C);
const Color _kAccent = Color(0xFF0A84FF);
const Color _kTextPrimary = Colors.white;
const Color _kTextSecondary = Color(0xFF8E8E93);
const Color _kToolbarBg = Color(0xFF2C2C2E);
const Color _kSearchBg = Color(0xFF3A3A3C);

// ── Built-in emoji data (no external package) ──────────────
// Categorised emoji lists — covers all common emojis.
const Map<String, List<String>> _emojiCategories = {
  '😀': [
    '😀',
    '😃',
    '😄',
    '😁',
    '😆',
    '😅',
    '🤣',
    '😂',
    '🙂',
    '🙃',
    '😉',
    '😊',
    '😇',
    '🥰',
    '😍',
    '🤩',
    '😘',
    '😗',
    '😚',
    '😙',
    '🥲',
    '😋',
    '😛',
    '😜',
    '🤪',
    '😝',
    '🤑',
    '🤗',
    '🤭',
    '🤫',
    '🤔',
    '🫡',
    '🤐',
    '🤨',
    '😐',
    '😑',
    '😶',
    '🫥',
    '😏',
    '😒',
    '🙄',
    '😬',
    '🤥',
    '😌',
    '😔',
    '😪',
    '🤤',
    '😴',
    '😷',
    '🤒',
    '🤕',
    '🤢',
    '🤮',
    '🥵',
    '🥶',
    '🥴',
    '😵',
    '🤯',
    '🤠',
    '🥳',
    '🥸',
    '😎',
    '🤓',
    '🧐',
    '😕',
    '🫤',
    '😟',
    '🙁',
    '☹️',
    '😮',
    '😯',
    '😲',
    '😳',
    '🥺',
    '🥹',
    '😦',
    '😧',
    '😨',
    '😰',
    '😥',
    '😢',
    '😭',
    '😱',
    '😖',
    '😣',
    '😞',
    '😓',
    '😩',
    '😫',
    '🥱',
    '😤',
    '😡',
    '😠',
    '🤬',
    '😈',
    '👿',
    '💀',
    '☠️',
    '💩',
    '🤡',
    '👹',
    '👺',
    '👻',
    '👽',
    '👾',
    '🤖',
    '😺',
    '😸',
    '😹',
    '😻',
    '😼',
    '😽',
    '🙀',
    '😿',
    '😾',
  ],
  '👋': [
    '👋',
    '🤚',
    '🖐️',
    '✋',
    '🖖',
    '🫱',
    '🫲',
    '🫳',
    '🫴',
    '👌',
    '🤌',
    '🤏',
    '✌️',
    '🤞',
    '🫰',
    '🤟',
    '🤘',
    '🤙',
    '👈',
    '👉',
    '👆',
    '🖕',
    '👇',
    '☝️',
    '🫵',
    '👍',
    '👎',
    '✊',
    '👊',
    '🤛',
    '🤜',
    '👏',
    '🙌',
    '🫶',
    '👐',
    '🤲',
    '🤝',
    '🙏',
    '💪',
    '🦾',
    '🦿',
    '🦵',
    '🦶',
    '👂',
    '🦻',
    '👃',
    '🧠',
    '🫀',
    '🫁',
    '🦷',
    '🦴',
    '👀',
    '👁️',
    '👅',
    '👄',
    '🫦',
    '💋',
    '👶',
    '🧒',
    '👦',
    '👧',
    '🧑',
    '👱',
    '👨',
    '🧔',
    '👩',
    '🧓',
    '👴',
    '👵',
    '🙍',
    '🙎',
    '🙅',
    '🙆',
    '💁',
    '🙋',
    '🧏',
    '🙇',
    '🤦',
    '🤷',
    '👮',
    '🕵️',
    '💂',
    '🥷',
    '👷',
    '🫅',
    '🤴',
    '👸',
    '👳',
    '👲',
    '🧕',
    '🤵',
    '👰',
    '🤰',
    '🫃',
    '🫄',
    '🤱',
    '👼',
    '🎅',
    '🤶',
    '🦸',
    '🦹',
    '🧙',
    '🧚',
    '🧛',
    '🧜',
    '🧝',
    '🧞',
    '🧟',
    '🧌',
    '💆',
    '💇',
    '🚶',
    '🧍',
    '🧎',
    '🏃',
    '💃',
    '🕺',
    '👯',
    '🧖',
    '🧗',
  ],
  '🐶': [
    '🐶',
    '🐱',
    '🐭',
    '🐹',
    '🐰',
    '🦊',
    '🐻',
    '🐼',
    '🐻‍❄️',
    '🐨',
    '🐯',
    '🦁',
    '🐮',
    '🐷',
    '🐽',
    '🐸',
    '🐵',
    '🙈',
    '🙉',
    '🙊',
    '🐒',
    '🐔',
    '🐧',
    '🐦',
    '🐤',
    '🐣',
    '🐥',
    '🦆',
    '🦅',
    '🦉',
    '🦇',
    '🐺',
    '🐗',
    '🐴',
    '🦄',
    '🐝',
    '🪱',
    '🐛',
    '🦋',
    '🐌',
    '🐞',
    '🐜',
    '🪰',
    '🪲',
    '🪳',
    '🦟',
    '🦗',
    '🕷️',
    '🕸️',
    '🦂',
    '🐢',
    '🐍',
    '🦎',
    '🦖',
    '🦕',
    '🐙',
    '🦑',
    '🦐',
    '🦞',
    '🦀',
    '🐡',
    '🐠',
    '🐟',
    '🐬',
    '🐳',
    '🐋',
    '🦈',
    '🦭',
    '🐊',
    '🐅',
    '🐆',
    '🦓',
    '🦍',
    '🦧',
    '🐘',
    '🦛',
    '🦏',
    '🐪',
    '🐫',
    '🦒',
    '🦘',
    '🦬',
    '🐃',
    '🐂',
    '🐄',
    '🐎',
    '🐖',
    '🐏',
    '🐑',
    '🦙',
    '🐐',
    '🦌',
    '🐕',
    '🐩',
    '🦮',
    '🐕‍🦺',
    '🐈',
    '🐈‍⬛',
    '🪶',
    '🐓',
    '🦃',
    '🦤',
    '🦚',
    '🦜',
    '🦢',
    '🦩',
    '🕊️',
    '🐇',
    '🦝',
    '🦨',
    '🦡',
    '🦫',
    '🦦',
    '🦥',
    '🐁',
    '🐀',
    '🐿️',
    '🦔',
    '🌵',
    '🎄',
    '🌲',
    '🌳',
    '🌴',
    '🪵',
    '🌱',
    '🌿',
    '☘️',
    '🍀',
    '🎍',
    '🪴',
    '🎋',
    '🍃',
    '🍂',
    '🍁',
    '🌾',
    '🪻',
    '🌺',
    '🌸',
    '🌼',
    '🌻',
    '🌹',
    '🥀',
    '💐',
    '🌷',
    '🪷',
    '🌱',
  ],
  '🍔': [
    '🍏',
    '🍎',
    '🍐',
    '🍊',
    '🍋',
    '🍌',
    '🍉',
    '🍇',
    '🍓',
    '🫐',
    '🍈',
    '🍒',
    '🍑',
    '🥭',
    '🍍',
    '🥥',
    '🥝',
    '🍅',
    '🍆',
    '🥑',
    '🥦',
    '🥬',
    '🥒',
    '🌶️',
    '🫑',
    '🌽',
    '🥕',
    '🫒',
    '🧄',
    '🧅',
    '🥔',
    '🍠',
    '🫘',
    '🥜',
    '🌰',
    '🫚',
    '🫛',
    '🍞',
    '🥐',
    '🥖',
    '🫓',
    '🥨',
    '🥯',
    '🥞',
    '🧇',
    '🧀',
    '🍖',
    '🍗',
    '🥩',
    '🥓',
    '🍔',
    '🍟',
    '🍕',
    '🌭',
    '🥪',
    '🌮',
    '🌯',
    '🫔',
    '🥙',
    '🧆',
    '🥚',
    '🍳',
    '🥘',
    '🍲',
    '🫕',
    '🥣',
    '🥗',
    '🍿',
    '🧈',
    '🧂',
    '🥫',
    '🍱',
    '🍘',
    '🍙',
    '🍚',
    '🍛',
    '🍜',
    '🍝',
    '🍠',
    '🍢',
    '🍣',
    '🍤',
    '🍥',
    '🥮',
    '🍡',
    '🥟',
    '🥠',
    '🥡',
    '🦀',
    '🦞',
    '🦐',
    '🦑',
    '🦪',
    '🍦',
    '🍧',
    '🍨',
    '🍩',
    '🍪',
    '🎂',
    '🍰',
    '🧁',
    '🥧',
    '🍫',
    '🍬',
    '🍭',
    '🍮',
    '🍯',
    '🍼',
    '🥛',
    '☕',
    '🫖',
    '🍵',
    '🍶',
    '🍾',
    '🍷',
    '🍸',
    '🍹',
    '🍺',
    '🍻',
    '🥂',
    '🥃',
    '🫗',
    '🥤',
    '🧋',
    '🧃',
    '🧉',
    '🧊',
  ],
  '⚽': [
    '⚽',
    '🏀',
    '🏈',
    '⚾',
    '🥎',
    '🎾',
    '🏐',
    '🏉',
    '🥏',
    '🎱',
    '🪀',
    '🏓',
    '🏸',
    '🏒',
    '🏑',
    '🥍',
    '🏏',
    '🪃',
    '🥅',
    '⛳',
    '🪁',
    '🏹',
    '🎣',
    '🤿',
    '🥊',
    '🥋',
    '🎽',
    '🛹',
    '🛼',
    '🛷',
    '⛸️',
    '🥌',
    '🎿',
    '⛷️',
    '🏂',
    '🪂',
    '🏋️',
    '🤼',
    '🤸',
    '⛹️',
    '🤺',
    '🤾',
    '🏌️',
    '🏇',
    '🧘',
    '🏄',
    '🏊',
    '🤽',
    '🚣',
    '🧗',
    '🚵',
    '🚴',
    '🏆',
    '🥇',
    '🥈',
    '🥉',
    '🏅',
    '🎖️',
    '🏵️',
    '🎗️',
    '🎫',
    '🎟️',
    '🎪',
    '🤹',
    '🎭',
    '🩰',
    '🎨',
    '🎬',
    '🎤',
    '🎧',
    '🎼',
    '🎹',
    '🥁',
    '🪘',
    '🎷',
    '🎺',
    '🪗',
    '🎸',
    '🪕',
    '🎻',
    '🪈',
    '🎲',
    '♟️',
    '🎯',
    '🎳',
    '🎮',
    '🕹️',
    '🎰',
  ],
  '🚗': [
    '🚗',
    '🚕',
    '🚙',
    '🚌',
    '🚎',
    '🏎️',
    '🚓',
    '🚑',
    '🚒',
    '🚐',
    '🛻',
    '🚚',
    '🚛',
    '🚜',
    '🏍️',
    '🛵',
    '🦽',
    '🦼',
    '🛺',
    '🚲',
    '🛴',
    '🛹',
    '🛼',
    '🚏',
    '🛣️',
    '🛤️',
    '🛞',
    '⛽',
    '🛞',
    '🚨',
    '🚥',
    '🚦',
    '🛑',
    '🚧',
    '⚓',
    '🛟',
    '⛵',
    '🛶',
    '🚤',
    '🛳️',
    '⛴️',
    '🛥️',
    '🚢',
    '✈️',
    '🛩️',
    '🛫',
    '🛬',
    '🪂',
    '💺',
    '🚁',
    '🚟',
    '🚠',
    '🚡',
    '🛰️',
    '🚀',
    '🛸',
    '🌍',
    '🌎',
    '🌏',
    '🗺️',
    '🧭',
    '🏔️',
    '⛰️',
    '🌋',
    '🗻',
    '🏕️',
    '🏖️',
    '🏜️',
    '🏝️',
    '🏞️',
    '🏟️',
    '🏛️',
    '🏗️',
    '🧱',
    '🪨',
    '🪵',
    '🛖',
    '🏘️',
    '🏚️',
    '🏠',
    '🏡',
    '🏢',
    '🏣',
    '🏤',
    '🏥',
    '🏦',
    '🏨',
    '🏩',
    '🏪',
    '🏫',
    '🏬',
    '🏭',
    '🏯',
    '🏰',
    '💒',
    '🗼',
    '🗽',
    '⛪',
    '🕌',
    '🛕',
    '🕍',
    '⛩️',
    '🕋',
    '⛲',
    '⛺',
    '🌁',
    '🌃',
    '🏙️',
    '🌄',
    '🌅',
    '🌆',
    '🌇',
    '🌉',
    '♨️',
    '🎠',
    '🛝',
    '🎡',
    '🎢',
    '💈',
    '🎪',
  ],
  '💡': [
    '💡',
    '🔦',
    '🏮',
    '🪔',
    '📔',
    '📕',
    '📖',
    '📗',
    '📘',
    '📙',
    '📚',
    '📓',
    '📒',
    '📃',
    '📜',
    '📄',
    '📰',
    '🗞️',
    '📑',
    '🔖',
    '🏷️',
    '💰',
    '🪙',
    '💴',
    '💵',
    '💶',
    '💷',
    '💸',
    '💳',
    '🧾',
    '💹',
    '✉️',
    '📧',
    '📨',
    '📩',
    '📤',
    '📥',
    '📦',
    '📫',
    '📪',
    '📬',
    '📭',
    '📮',
    '🗳️',
    '✏️',
    '✒️',
    '🖋️',
    '🖊️',
    '🖌️',
    '🖍️',
    '📝',
    '💼',
    '📁',
    '📂',
    '🗂️',
    '📅',
    '📆',
    '🗒️',
    '🗓️',
    '📇',
    '📈',
    '📉',
    '📊',
    '📋',
    '📌',
    '📍',
    '📎',
    '🖇️',
    '📏',
    '📐',
    '✂️',
    '🗃️',
    '🗄️',
    '🗑️',
    '🔒',
    '🔓',
    '🔏',
    '🔐',
    '🔑',
    '🗝️',
    '🔨',
    '🪓',
    '⛏️',
    '⚒️',
    '🛠️',
    '🗡️',
    '⚔️',
    '🔫',
    '🪃',
    '🛡️',
    '🪚',
    '🔧',
    '🪛',
    '🔩',
    '⚙️',
    '🗜️',
    '⚖️',
    '🦯',
    '🔗',
    '⛓️',
    '🪝',
    '🧰',
    '🧲',
    '🪜',
    '⚗️',
    '🧪',
    '🧫',
    '🧬',
    '🔬',
    '🔭',
    '📡',
    '💉',
    '🩸',
    '💊',
    '🩹',
    '🩼',
    '🩺',
    '🩻',
    '🚪',
    '🛗',
    '🪞',
    '🪟',
    '🛏️',
    '🛋️',
    '🪑',
    '🚽',
    '🪠',
    '🚿',
    '🛁',
    '🪤',
    '🪒',
    '🧴',
    '🧷',
    '🧹',
    '🧺',
    '🧻',
    '🪣',
    '🧼',
    '🫧',
    '🪥',
    '🧽',
    '🧯',
    '🛒',
    '🚬',
    '⚰️',
    '🪦',
    '⚱️',
    '🗿',
    '🪧',
    '🪪',
  ],
  '❤️': [
    '❤️',
    '🧡',
    '💛',
    '💚',
    '💙',
    '💜',
    '🖤',
    '🤍',
    '🤎',
    '💔',
    '❤️‍🔥',
    '❤️‍🩹',
    '❣️',
    '💕',
    '💞',
    '💓',
    '💗',
    '💖',
    '💘',
    '💝',
    '💟',
    '☮️',
    '✝️',
    '☪️',
    '🕉️',
    '☸️',
    '✡️',
    '🔯',
    '🕎',
    '☯️',
    '☦️',
    '🛐',
    '⛎',
    '♈',
    '♉',
    '♊',
    '♋',
    '♌',
    '♍',
    '♎',
    '♏',
    '♐',
    '♑',
    '♒',
    '♓',
    '🆔',
    '⚛️',
    '🉑',
    '☢️',
    '☣️',
    '📴',
    '📳',
    '🈶',
    '🈚',
    '🈸',
    '🈺',
    '🈷️',
    '✴️',
    '🆚',
    '💮',
    '🉐',
    '㊙️',
    '㊗️',
    '🈴',
    '🈵',
    '🈹',
    '🈲',
    '🅰️',
    '🅱️',
    '🆎',
    '🆑',
    '🅾️',
    '🆘',
    '❌',
    '⭕',
    '🛑',
    '⛔',
    '📛',
    '🚫',
    '💯',
    '💢',
    '♨️',
    '🚷',
    '🚯',
    '🚳',
    '🚱',
    '🔞',
    '📵',
    '🚭',
    '❗',
    '❕',
    '❓',
    '❔',
    '‼️',
    '⁉️',
    '🔅',
    '🔆',
    '〽️',
    '⚠️',
    '🚸',
    '🔱',
    '⚜️',
    '🔰',
    '♻️',
    '✅',
    '🈯',
    '💹',
    '❇️',
    '✳️',
    '❎',
    '🌐',
    '💠',
    'Ⓜ️',
    '🌀',
    '💤',
    '🏧',
    '🚾',
    '♿',
    '🅿️',
    '🛗',
    '🈳',
    '🈂️',
    '🛂',
    '🛃',
    '🛄',
    '🛅',
    '🚹',
    '🚺',
    '🚻',
    '🚼',
    '🚮',
    '🎦',
    '📶',
    '🈁',
    '🔣',
    'ℹ️',
    '🔤',
    '🔡',
    '🔠',
    '🆖',
    '🆗',
    '🆙',
    '🆒',
    '🆕',
    '🆓',
    '0️⃣',
    '1️⃣',
    '2️⃣',
    '3️⃣',
    '4️⃣',
    '5️⃣',
    '6️⃣',
    '7️⃣',
    '8️⃣',
    '9️⃣',
    '🔟',
    '🔢',
    '#️⃣',
    '*️⃣',
    '⏏️',
    '▶️',
    '⏸️',
    '⏯️',
    '⏹️',
    '⏺️',
    '⏭️',
    '⏮️',
    '⏩',
    '⏪',
    '⏫',
    '⏬',
    '◀️',
    '🔼',
    '🔽',
    '➡️',
    '⬅️',
    '⬆️',
    '⬇️',
    '↗️',
    '↘️',
    '↙️',
    '↖️',
    '↕️',
    '↔️',
    '↩️',
    '↪️',
    '⤴️',
    '⤵️',
    '🔀',
    '🔁',
    '🔂',
    '🔄',
    '🔃',
    '🎵',
    '🎶',
    '➕',
    '➖',
    '➗',
    '✖️',
    '🟰',
    '♾️',
    '💲',
    '💱',
    '™️',
    '©️',
    '®️',
    '〰️',
    '➰',
    '➿',
    '🔚',
    '🔙',
    '🔛',
    '🔝',
    '🔜',
    '✔️',
    '☑️',
    '🔘',
    '🔴',
    '🟠',
    '🟡',
    '🟢',
    '🔵',
    '🟣',
    '⚫',
    '⚪',
    '🟤',
    '🔺',
    '🔻',
    '🔸',
    '🔹',
    '🔶',
    '🔷',
    '🔳',
    '🔲',
    '▪️',
    '▫️',
    '◾',
    '◽',
    '◼️',
    '◻️',
    '🟥',
    '🟧',
    '🟨',
    '🟩',
    '🟦',
    '🟪',
    '⬛',
    '⬜',
    '🟫',
    '🔈',
    '🔇',
    '🔉',
    '🔊',
    '🔔',
    '🔕',
    '📣',
    '📢',
    '🃏',
    '🀄',
    '🎴',
    '🔁',
    '🕐',
    '🕑',
    '🕒',
    '🕓',
    '🕔',
    '🕕',
    '🕖',
    '🕗',
    '🕘',
    '🕙',
    '🕚',
    '🕛',
    '🏳️',
    '🏴',
    '🏁',
    '🚩',
    '🏳️‍🌈',
    '🏳️‍⚧️',
    '🏴‍☠️',
  ],
};

/// Category icons for the emoji tab bar.
const List<String> _categoryKeys = [
  '😀',
  '👋',
  '🐶',
  '🍔',
  '⚽',
  '🚗',
  '💡',
  '❤️',
];

/// Emoji search tags: tappable chips that filter emojis by keyword.
/// Each tag maps to a list of matching emojis.
const Map<String, List<String>> _emojiSearchTags = {
  '😊 Happy': [
    '😀',
    '😃',
    '😄',
    '😁',
    '😆',
    '😅',
    '🤣',
    '😂',
    '🙂',
    '😊',
    '😇',
    '🥳',
    '😎',
    '🤩',
    '😋',
  ],
  '😢 Sad': [
    '😢',
    '😭',
    '😞',
    '😔',
    '😟',
    '🙁',
    '☹️',
    '😩',
    '😫',
    '🥺',
    '🥹',
    '😥',
    '😰',
    '😿',
  ],
  '❤️ Love': [
    '❤️',
    '🧡',
    '💛',
    '💚',
    '💙',
    '💜',
    '🖤',
    '🤍',
    '🤎',
    '💔',
    '❤️‍🔥',
    '❤️‍🩹',
    '❣️',
    '💕',
    '💞',
    '💓',
    '💗',
    '💖',
    '💘',
    '💝',
    '💟',
    '🥰',
    '😍',
    '😘',
    '😗',
    '😚',
    '😙',
    '💋',
    '💑',
    '💏',
  ],
  '😡 Angry': ['😡', '😠', '🤬', '😤', '👿', '💢'],
  '🔥 Fire': ['🔥', '💥', '⚡', '✨', '🌟', '⭐', '💫', '🎇', '🎆'],
  '👍 Hand': [
    '👍',
    '👎',
    '👋',
    '🤚',
    '🖐️',
    '✋',
    '🖖',
    '👌',
    '🤌',
    '🤏',
    '✌️',
    '🤞',
    '🤟',
    '🤘',
    '🤙',
    '👈',
    '👉',
    '👆',
    '👇',
    '☝️',
    '👏',
    '🙌',
    '👐',
    '🤲',
    '🤝',
    '🙏',
    '💪',
  ],
  '😂 Funny': [
    '😂',
    '🤣',
    '😆',
    '😅',
    '🤪',
    '😜',
    '😝',
    '😛',
    '🤡',
    '🙃',
    '😏',
    '😹',
  ],
  '🎉 Party': [
    '🎉',
    '🎊',
    '🥳',
    '🎈',
    '🎁',
    '🎂',
    '🎀',
    '🎆',
    '🎇',
    '🪅',
    '🎏',
    '🎐',
  ],
  '🐶 Animal': [
    '🐶',
    '🐱',
    '🐭',
    '🐹',
    '🐰',
    '🦊',
    '🐻',
    '🐼',
    '🐨',
    '🐯',
    '🦁',
    '🐮',
    '🐷',
    '🐸',
    '🐵',
    '🐔',
    '🐧',
    '🐦',
    '🦆',
    '🦅',
    '🦉',
    '🐍',
    '🐢',
    '🐙',
    '🦋',
    '🐝',
    '🐞',
  ],
  '🍕 Food': [
    '🍕',
    '🍔',
    '🍟',
    '🌭',
    '🍿',
    '🌮',
    '🌯',
    '🍣',
    '🍜',
    '🍝',
    '🍰',
    '🎂',
    '🍩',
    '🍪',
    '🍫',
    '🍬',
    '🍭',
    '🍦',
    '☕',
    '🍵',
    '🍺',
    '🍷',
    '🥤',
  ],
  '⚽ Sport': [
    '⚽',
    '🏀',
    '🏈',
    '⚾',
    '🎾',
    '🏐',
    '🏉',
    '🎱',
    '🏓',
    '🏸',
    '🏒',
    '🏑',
    '⛳',
    '🏹',
    '🥊',
    '🥋',
    '🏆',
    '🥇',
    '🥈',
    '🥉',
    '🏅',
  ],
  '🌍 Travel': [
    '🌍',
    '🌎',
    '🌏',
    '✈️',
    '🚀',
    '🛸',
    '🚗',
    '🚕',
    '🚌',
    '🏠',
    '🏢',
    '🏰',
    '🗼',
    '🗽',
    '⛪',
    '🕌',
    '🏖️',
    '🏔️',
    '🌋',
    '⛰️',
  ],
  '😴 Sleep': ['😴', '😪', '🥱', '💤', '🛏️', '🌙', '🌜', '🌛', '⭐'],
  '🎵 Music': [
    '🎵',
    '🎶',
    '🎼',
    '🎹',
    '🥁',
    '🎷',
    '🎺',
    '🎸',
    '🪕',
    '🎻',
    '🎤',
    '🎧',
    '🎙️',
  ],
  '💰 Money': [
    '💰',
    '💵',
    '💴',
    '💶',
    '💷',
    '💸',
    '💳',
    '🪙',
    '🤑',
    '💲',
    '💹',
  ],
  '🌈 Nature': [
    '🌈',
    '🌸',
    '🌼',
    '🌻',
    '🌹',
    '🌺',
    '🌷',
    '🍀',
    '🌿',
    '🍃',
    '🍂',
    '🍁',
    '🌾',
    '🌵',
    '🌲',
    '🌳',
    '🌴',
  ],
  '😷 Sick': [
    '😷',
    '🤒',
    '🤕',
    '🤢',
    '🤮',
    '🥵',
    '🥶',
    '🥴',
    '😵',
    '🤯',
    '💉',
    '💊',
    '🩹',
    '🩺',
  ],
  '👻 Scary': [
    '👻',
    '💀',
    '☠️',
    '👽',
    '👾',
    '🤖',
    '👹',
    '👺',
    '😈',
    '👿',
    '🎃',
  ],
  '☀️ Weather': [
    '☀️',
    '🌤️',
    '⛅',
    '🌥️',
    '☁️',
    '🌦️',
    '🌧️',
    '⛈️',
    '🌩️',
    '🌨️',
    '❄️',
    '☃️',
    '⛄',
    '🌪️',
    '🌫️',
    '🌊',
    '💧',
    '💦',
    '☔',
    '🌈',
  ],
};

/// Emoji keyword index: maps lowercase search keywords (English + Gujarati)
/// to emoji search tag keys for filtering.
const Map<String, String> _emojiKeywordIndex = {
  // English keywords
  'happy': '😊 Happy',
  'smile': '😊 Happy',
  'joy': '😊 Happy',
  'laugh': '😊 Happy',
  'grin': '😊 Happy',
  'sad': '😢 Sad', 'cry': '😢 Sad', 'tear': '😢 Sad', 'upset': '😢 Sad',
  'love': '❤️ Love',
  'heart': '❤️ Love',
  'kiss': '❤️ Love',
  'romance': '❤️ Love',
  'angry': '😡 Angry',
  'mad': '😡 Angry',
  'rage': '😡 Angry',
  'fury': '😡 Angry',
  'fire': '🔥 Fire',
  'flame': '🔥 Fire',
  'hot': '🔥 Fire',
  'star': '🔥 Fire',
  'spark': '🔥 Fire',
  'hand': '👍 Hand',
  'thumb': '👍 Hand',
  'wave': '👍 Hand',
  'clap': '👍 Hand',
  'point': '👍 Hand',
  'pray': '👍 Hand',
  'funny': '😂 Funny',
  'lol': '😂 Funny',
  'haha': '😂 Funny',
  'joke': '😂 Funny',
  'rofl': '😂 Funny',
  'party': '🎉 Party',
  'celebrate': '🎉 Party',
  'birthday': '🎉 Party',
  'gift': '🎉 Party',
  'balloon': '🎉 Party',
  'animal': '🐶 Animal',
  'dog': '🐶 Animal',
  'cat': '🐶 Animal',
  'pet': '🐶 Animal',
  'bird': '🐶 Animal',
  'food': '🍕 Food',
  'eat': '🍕 Food',
  'pizza': '🍕 Food',
  'drink': '🍕 Food',
  'coffee': '🍕 Food',
  'cake': '🍕 Food',
  'sport': '⚽ Sport',
  'game': '⚽ Sport',
  'football': '⚽ Sport',
  'cricket': '⚽ Sport',
  'ball': '⚽ Sport',
  'trophy': '⚽ Sport',
  'travel': '🌍 Travel',
  'world': '🌍 Travel',
  'plane': '🌍 Travel',
  'car': '🌍 Travel',
  'house': '🌍 Travel',
  'city': '🌍 Travel',
  'sleep': '😴 Sleep',
  'tired': '😴 Sleep',
  'night': '😴 Sleep',
  'moon': '😴 Sleep',
  'dream': '😴 Sleep',
  'music': '🎵 Music',
  'song': '🎵 Music',
  'sing': '🎵 Music',
  'guitar': '🎵 Music',
  'drum': '🎵 Music',
  'money': '💰 Money',
  'cash': '💰 Money',
  'dollar': '💰 Money',
  'rich': '💰 Money',
  'pay': '💰 Money',
  'nature': '🌈 Nature',
  'flower': '🌈 Nature',
  'tree': '🌈 Nature',
  'plant': '🌈 Nature',
  'leaf': '🌈 Nature',
  'rainbow': '🌈 Nature',
  'sick': '😷 Sick',
  'ill': '😷 Sick',
  'fever': '😷 Sick',
  'cold': '😷 Sick',
  'medicine': '😷 Sick',
  'scary': '👻 Scary',
  'ghost': '👻 Scary',
  'skull': '👻 Scary',
  'devil': '👻 Scary',
  'alien': '👻 Scary',
  'halloween': '👻 Scary',
  'weather': '☀️ Weather',
  'sun': '☀️ Weather',
  'rain': '☀️ Weather',
  'snow': '☀️ Weather',
  'cloud': '☀️ Weather',
  'wind': '☀️ Weather',
  // Gujarati keywords
  'ખુશ': '😊 Happy',
  'હસવું': '😊 Happy',
  'આનંદ': '😊 Happy',
  'હાસ્ય': '😂 Funny',
  'હસી': '😂 Funny',
  'દુખ': '😢 Sad', 'રડવું': '😢 Sad', 'ઉદાસ': '😢 Sad', 'આંસુ': '😢 Sad',
  'પ્રેમ': '❤️ Love',
  'પ્યાર': '❤️ Love',
  'દિલ': '❤️ Love',
  'કિસ': '❤️ Love',
  'લગ્ન': '❤️ Love',
  'ગુસ્સો': '😡 Angry', 'ગુસ્સા': '😡 Angry', 'ક્રોધ': '😡 Angry',
  'આગ': '🔥 Fire', 'જ્વાલા': '🔥 Fire', 'સ્ટાર': '🔥 Fire', 'તારા': '🔥 Fire',
  'હાથ': '👍 Hand', 'અંગૂઠો': '👍 Hand', 'તાલી': '👍 Hand',
  'પાર્ટી': '🎉 Party', 'ઉજવણી': '🎉 Party', 'જન્મદિવસ': '🎉 Party',
  'પ્રાણી': '🐶 Animal',
  'કૂતરો': '🐶 Animal',
  'બિલાડી': '🐶 Animal',
  'પશુ': '🐶 Animal',
  'ખોરાક': '🍕 Food',
  'જમવું': '🍕 Food',
  'પીઝા': '🍕 Food',
  'ચા': '🍕 Food',
  'કેક': '🍕 Food',
  'પીવું': '🍕 Food',
  'રમત': '⚽ Sport',
  'રમતગમત': '⚽ Sport',
  'ક્રિકેટ': '⚽ Sport',
  'ફુટબોલ': '⚽ Sport',
  'ટ્રોફી': '⚽ Sport',
  'મુસાફરી': '🌍 Travel',
  'વિશ્વ': '🌍 Travel',
  'ઘર': '🌍 Travel',
  'ગાડી': '🌍 Travel',
  'વિમાન': '🌍 Travel',
  'નિદ્રા': '😴 Sleep',
  'ઊંઘ': '😴 Sleep',
  'રાત': '😴 Sleep',
  'ચંદ્ર': '😴 Sleep',
  'થાક': '😴 Sleep',
  'સંગીત': '🎵 Music',
  'ગીત': '🎵 Music',
  'ગાવું': '🎵 Music',
  'વાદ્ય': '🎵 Music',
  'પૈસા': '💰 Money', 'રૂપિયા': '💰 Money', 'ધન': '💰 Money',
  'કુદરત': '🌈 Nature',
  'ફૂલ': '🌈 Nature',
  'વૃક્ષ': '🌈 Nature',
  'મેઘધનુષ': '🌈 Nature',
  'પાન': '🌈 Nature',
  'બીમાર': '😷 Sick', 'તાવ': '😷 Sick', 'શરદી': '😷 Sick', 'દવા': '😷 Sick',
  'ભૂત': '👻 Scary', 'ડરાવણું': '👻 Scary', 'ભય': '👻 Scary',
  'હવામાન': '☀️ Weather',
  'સૂર્ય': '☀️ Weather',
  'વરસાદ': '☀️ Weather',
  'બરફ': '☀️ Weather',
  'વાદળ': '☀️ Weather',
  'પવન': '☀️ Weather',
};

/// Quick-search tags for GIF search (sent to Tenor API).
const List<String> _gifSearchTags = [
  '😂 Funny',
  '👍 Thumbs Up',
  '❤️ Love',
  '🎉 Celebrate',
  '💃 Dance',
  '😢 Sad',
  '😡 Angry',
  '🤔 Thinking',
  '👏 Clap',
  '🙏 Thank You',
  '👋 Hello',
  '😎 Cool',
  '🔥 Fire',
  '🎂 Birthday',
  '😱 Shocked',
  '🐶 Dog',
  '🐱 Cat',
  '👶 Baby',
  '🏏 Cricket',
];

/// Emoji & GIF picker panel rendered inside the keyboard area.
///
/// Two tabs: Emoji (custom built-in) and GIF (Tenor API).
/// Both have integrated search bars.
class EmojiGifPanel extends StatefulWidget {
  final KeyboardProvider provider;
  final double height;

  const EmojiGifPanel({
    super.key,
    required this.provider,
    required this.height,
  });

  @override
  State<EmojiGifPanel> createState() => _EmojiGifPanelState();
}

class _EmojiGifPanelState extends State<EmojiGifPanel>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Emoji state
  int _selectedCategory = 0;
  List<String> _filteredEmojis = [];
  bool _isSearchingEmojis = false;
  String? _activeEmojiTag;

  // GIF state
  List<_GifItem> _gifs = [];
  bool _isLoadingGifs = false;
  String _lastGifQuery = '';
  String? _activeGifTag;
  String? _gifError; // non-null when last load failed

  // Search bar + inline keyboard state
  bool _searchActive = false; // true when user tapped the search icon
  String _searchText = ''; // current typed text in search bar
  bool _useGujarati = true; // toggle Gujarati / English mini keyboard
  bool _showMiniKeyboard = true; // false = hide keyboard, show results
  int _symbolPage = 0; // 0 = ABC, 1 = symbols page 1, 2 = symbols page 2

  // Tenor API
  static const _tenorApiKey = 'AIzaSyAyimkuYQYF_FXVALexPuGQctUWRURdCYQ';
  static const _tenorBase = 'https://tenor.googleapis.com/v2';
  static const int _gifFetchLimit = 12;
  static const int _gifPreviewCacheWidth = 240;
  static const int _gifPreviewCacheHeight = 180;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    // Re-apply search when switching tabs so results carry over
    _tabController.addListener(() {
      if (_searchActive && _searchText.isNotEmpty) {
        _applySearch();
      }
    });
    _loadTrendingGifs();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _releaseGifMemory();
    super.dispose();
  }

  void _releaseGifMemory() {
    _gifs = const [];
    // Trim decoded image memory used by the GIF panel.
    PaintingBinding.instance.imageCache.clearLiveImages();
    PaintingBinding.instance.imageCache.clear();
  }

  KeyboardProvider get _provider => widget.provider;

  // ── Emoji chip search ─────────────────────────────────────

  void _onEmojiTagTap(String tag) {
    if (_activeEmojiTag == tag) {
      setState(() {
        _activeEmojiTag = null;
        _isSearchingEmojis = false;
        _filteredEmojis = [];
      });
      return;
    }
    final emojis = _emojiSearchTags[tag] ?? [];
    setState(() {
      _activeEmojiTag = tag;
      _isSearchingEmojis = true;
      _filteredEmojis = emojis;
    });
  }

  // ── Inline search keyboard methods ─────────────────────

  void _openSearch() {
    setState(() {
      _searchActive = true;
      _searchText = '';
      _showMiniKeyboard = true;
      _symbolPage = 0;
    });
  }

  void _closeSearch() {
    setState(() {
      _searchActive = false;
      _searchText = '';
      _showMiniKeyboard = true;
      _symbolPage = 0;
      _activeEmojiTag = null;
      _isSearchingEmojis = false;
      _filteredEmojis = [];
      _activeGifTag = null;
    });
    // If on GIF tab, reload trending
    if (_tabController.index == 1) {
      _lastGifQuery = '';
      _loadTrendingGifs();
    }
  }

  void _onMiniKeyTap(String char) {
    setState(() {
      _searchText += char;
    });
    _applySearch();
  }

  void _onMiniBackspace() {
    if (_searchText.isEmpty) return;
    setState(() {
      // Handle multi-codeunit Gujarati chars
      final runes = _searchText.runes.toList();
      runes.removeLast();
      _searchText = String.fromCharCodes(runes);
    });
    _applySearch();
  }

  void _submitSearch() {
    if (_searchText.trim().isEmpty) return;
    _applySearch();
    setState(() => _showMiniKeyboard = false);
  }

  void _applySearch() {
    final query = _searchText.trim().toLowerCase();
    if (query.isEmpty) {
      setState(() {
        _isSearchingEmojis = false;
        _filteredEmojis = [];
        _activeEmojiTag = null;
        _activeGifTag = null;
      });
      if (_tabController.index == 1) {
        _lastGifQuery = '';
        _loadTrendingGifs();
      }
      return;
    }

    // ── Emoji tab: keyword-based search ──
    if (_tabController.index == 0) {
      // Collect matching tags from keyword index
      final matchedTags = <String>{};
      for (final entry in _emojiKeywordIndex.entries) {
        if (entry.key.contains(query) || query.contains(entry.key)) {
          matchedTags.add(entry.value);
        }
      }
      // Also check tag display names
      for (final tag in _emojiSearchTags.keys) {
        final tagLower = tag.toLowerCase();
        if (tagLower.contains(query)) {
          matchedTags.add(tag);
        }
      }
      // Merge all emojis from matched tags
      final results = <String>[];
      for (final tag in matchedTags) {
        results.addAll(_emojiSearchTags[tag] ?? []);
      }
      // Deduplicate
      final uniqueResults = results.toSet().toList();
      setState(() {
        _isSearchingEmojis = true;
        _filteredEmojis = uniqueResults;
        _activeEmojiTag = null;
      });
    }

    // ── GIF tab: search via Tenor API ──
    if (_tabController.index == 1) {
      setState(() => _activeGifTag = null);
      _searchGifs(query);
    }
  }

  // ── GIF API ────────────────────────────────────────────────

  Future<void> _loadTrendingGifs() async {
    setState(() {
      _isLoadingGifs = true;
      _gifError = null;
    });
    try {
      final uri = Uri.parse(
        '$_tenorBase/featured?key=$_tenorApiKey&limit=$_gifFetchLimit&media_filter=tinygif',
      );
      debugPrint('Tenor request: $uri');
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      debugPrint('Tenor response: ${resp.statusCode}');
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final results = (data['results'] as List?) ?? [];
        _gifs = results.map((r) => _GifItem.fromTenor(r)).toList();
        _gifError = null;
      } else {
        _gifError = 'Tenor API error (${resp.statusCode})';
        debugPrint('Tenor trending failed: ${resp.statusCode} ${resp.body}');
      }
    } catch (e) {
      _gifError = 'નેટવર્ક ભૂલ: $e';
      debugPrint('Tenor trending error: $e');
    }
    if (mounted) setState(() => _isLoadingGifs = false);
  }

  Future<void> _searchGifs(String query) async {
    if (query.trim().isEmpty) {
      _loadTrendingGifs();
      return;
    }
    if (query == _lastGifQuery) return;
    _lastGifQuery = query;
    setState(() {
      _isLoadingGifs = true;
      _gifError = null;
    });
    try {
      final uri = Uri.parse(
        '$_tenorBase/search?key=$_tenorApiKey&q=${Uri.encodeComponent(query)}'
        '&limit=$_gifFetchLimit&media_filter=tinygif',
      );
      debugPrint('Tenor search: $uri');
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      debugPrint('Tenor search response: ${resp.statusCode}');
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final results = (data['results'] as List?) ?? [];
        _gifs = results.map((r) => _GifItem.fromTenor(r)).toList();
        _gifError = null;
      } else {
        _gifError = 'Tenor API error (${resp.statusCode})';
        debugPrint('Tenor search failed: ${resp.statusCode} ${resp.body}');
      }
    } catch (e) {
      _gifError = 'નેટવર્ક ભૂલ: $e';
      debugPrint('Tenor search error: $e');
    }
    if (mounted) setState(() => _isLoadingGifs = false);
  }

  void _onGifTagTap(String tag) {
    // Extract the text part after the emoji icon
    final query = tag.contains(' ') ? tag.split(' ').sublist(1).join(' ') : tag;
    if (_activeGifTag == tag) {
      // Deselect: go back to trending
      setState(() => _activeGifTag = null);
      _lastGifQuery = '';
      _loadTrendingGifs();
      return;
    }
    setState(() => _activeGifTag = tag);
    _searchGifs(query);
  }

  void _insertEmoji(String emoji) {
    _provider.insertCharacter(emoji);
  }

  void _insertGifUrl(String url) {
    _provider.insertGif(url);
  }

  // ── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      color: _kBgColor,
      child: Column(
        children: [
          _buildHeader(),
          _buildTabBar(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [_buildEmojiTab(), _buildGifTab()],
            ),
          ),
        ],
      ),
    );
  }

  /// Top header row with back button and title.
  Widget _buildHeader() {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: _kToolbarBg,
        border: Border(bottom: BorderSide(color: _kCardBorder, width: 0.5)),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () {
              _releaseGifMemory();
              _provider.closeEmojiPanel();
            },
            borderRadius: BorderRadius.circular(6),
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: _kTextSecondary,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Text(
            'ઇમોજી & GIF',
            style: TextStyle(
              color: _kTextPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          // Search toggle
          InkWell(
            onTap: _searchActive ? _closeSearch : _openSearch,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                _searchActive ? Icons.close : Icons.search_rounded,
                color: _searchActive ? _kAccent : _kTextSecondary,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 2),
          // Backspace shortcut
          InkWell(
            onTap: () {
              _provider.deleteCharacter();
              _provider.clearActiveConsonant();
            },
            borderRadius: BorderRadius.circular(6),
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(
                Icons.backspace_outlined,
                color: _kTextSecondary,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tab bar for Emoji / GIF switching.
  Widget _buildTabBar() {
    return Container(
      height: 36,
      color: _kToolbarBg,
      child: TabBar(
        controller: _tabController,
        indicatorColor: _kAccent,
        indicatorWeight: 2.5,
        labelColor: _kTextPrimary,
        unselectedLabelColor: _kTextSecondary,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 13),
        dividerHeight: 0.5,
        dividerColor: _kCardBorder,
        tabs: const [
          Tab(text: 'ઇમોજી'),
          Tab(text: 'GIF'),
        ],
      ),
    );
  }

  // ── Emoji tab ──────────────────────────────────────────────

  Widget _buildEmojiTab() {
    // Typing mode: search bar + full keyboard
    if (_searchActive && _showMiniKeyboard) {
      return Column(
        children: [
          _buildSearchBar(),
          Expanded(child: _buildSearchKeyboard()),
        ],
      );
    }
    // Results mode or default mode
    return Column(
      children: [
        if (_searchActive) _buildSearchBar(),
        if (!_searchActive) _buildEmojiSearchChips(),
        if (!_isSearchingEmojis && !_searchActive) _buildEmojiCategoryBar(),
        Expanded(child: _buildEmojiGrid()),
      ],
    );
  }

  /// Horizontal scrollable row of tappable emoji search tags.
  Widget _buildEmojiSearchChips() {
    return Container(
      height: 38,
      color: _kBgColor,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _emojiSearchTags.length,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        itemBuilder: (context, index) {
          final tag = _emojiSearchTags.keys.elementAt(index);
          final isActive = _activeEmojiTag == tag;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: GestureDetector(
              onTap: () => _onEmojiTagTap(tag),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isActive ? _kAccent : _kSearchBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    tag,
                    style: TextStyle(
                      color: isActive ? Colors.white : _kTextSecondary,
                      fontSize: 12,
                      fontWeight: isActive
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmojiCategoryBar() {
    return Container(
      height: 36,
      color: _kToolbarBg,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _categoryKeys.length,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemBuilder: (context, index) {
          final isActive = _selectedCategory == index;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = index),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              decoration: BoxDecoration(
                color: isActive
                    ? _kAccent.withValues(alpha: 0.2)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: isActive ? Border.all(color: _kAccent, width: 1) : null,
              ),
              child: Center(
                child: Text(
                  _categoryKeys[index],
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmojiGrid() {
    final emojis = _isSearchingEmojis
        ? _filteredEmojis
        : (_emojiCategories[_categoryKeys[_selectedCategory]] ?? []);

    if (emojis.isEmpty) {
      return const Center(
        child: Text(
          'કોઈ ઇમોજી મળ્યા નથી',
          style: TextStyle(color: _kTextSecondary, fontSize: 13),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 8,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
      ),
      itemCount: emojis.length,
      itemBuilder: (context, index) {
        final emoji = emojis[index];
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => _insertEmoji(emoji),
            child: Center(
              child: Text(emoji, style: const TextStyle(fontSize: 24)),
            ),
          ),
        );
      },
    );
  }

  // ── GIF tab ────────────────────────────────────────────────

  Widget _buildGifTab() {
    // Typing mode: search bar + full keyboard
    if (_searchActive && _showMiniKeyboard) {
      return Column(
        children: [
          _buildSearchBar(),
          Expanded(child: _buildSearchKeyboard()),
        ],
      );
    }
    // Results mode or default mode
    return Column(
      children: [
        if (_searchActive) _buildSearchBar(),
        if (!_searchActive) _buildGifSearchChips(),
        // Powered by Tenor badge
        Container(
          padding: const EdgeInsets.only(right: 10, bottom: 2),
          alignment: Alignment.centerRight,
          color: _kBgColor,
          child: const Text(
            'Powered by Tenor',
            style: TextStyle(color: _kTextSecondary, fontSize: 9),
          ),
        ),
        // GIF grid
        Expanded(
          child: _isLoadingGifs
              ? const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _kAccent,
                    ),
                  ),
                )
              : _gifs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _gifError != null
                            ? Icons.wifi_off_rounded
                            : Icons.gif_box_outlined,
                        color: _kTextSecondary,
                        size: 36,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _gifError != null
                            ? 'GIF લોડ થઈ શક્યા નહીં'
                            : 'કોઈ GIF મળ્યા નથી',
                        style: const TextStyle(
                          color: _kTextSecondary,
                          fontSize: 13,
                        ),
                      ),
                      if (_gifError != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _gifError!,
                          style: const TextStyle(
                            color: _kTextSecondary,
                            fontSize: 10,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () {
                            _lastGifQuery = '';
                            _loadTrendingGifs();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _kAccent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Text(
                              'ફરી પ્રયાસ કરો',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  cacheExtent: 280,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 1.4,
                  ),
                  itemCount: _gifs.length,
                  itemBuilder: (context, index) {
                    final gif = _gifs[index];
                    return _buildGifCard(gif);
                  },
                ),
        ),
      ],
    );
  }

  /// Horizontal scrollable row of tappable GIF search tags.
  Widget _buildGifSearchChips() {
    return Container(
      height: 38,
      color: _kBgColor,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _gifSearchTags.length,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        itemBuilder: (context, index) {
          final tag = _gifSearchTags[index];
          final isActive = _activeGifTag == tag;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: GestureDetector(
              onTap: () => _onGifTagTap(tag),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isActive ? _kAccent : _kSearchBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    tag,
                    style: TextStyle(
                      color: isActive ? Colors.white : _kTextSecondary,
                      fontSize: 12,
                      fontWeight: isActive
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Search bar + inline keyboard ─────────────────────────

  /// SwiftKey-style search bar with → submit button.
  Widget _buildSearchBar() {
    return Container(
      height: 38,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          // Search field
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: _kSearchBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, color: _kTextSecondary, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (!_showMiniKeyboard) {
                          setState(() {
                            _showMiniKeyboard = true;
                            _symbolPage = 0;
                          });
                        }
                      },
                      child: Text(
                        _searchText.isEmpty
                            ? (_tabController.index == 0
                                  ? 'ઇમોજી શોધો...'
                                  : 'GIF શોધો...')
                            : _searchText,
                        style: TextStyle(
                          color: _searchText.isEmpty
                              ? _kTextSecondary
                              : _kTextPrimary,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (_searchText.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        setState(() => _searchText = '');
                        _applySearch();
                      },
                      child: const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.close,
                          color: _kTextSecondary,
                          size: 16,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Submit → button
          GestureDetector(
            onTap: _submitSearch,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _searchText.isNotEmpty
                    ? _kAccent
                    : const Color(0xFF636366),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Full inline keyboard with Gujarati/English + symbol pages.
  /// Matches SwiftKey layout: numbers + QWERTY/Gujarati + control row.
  Widget _buildSearchKeyboard() {
    final rows = _getSearchKeyRows();
    return Container(
      color: _kBgColor,
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: Column(
        children: [
          // Character rows (expand equally to fill space)
          ...rows.map(
            (row) => Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: row.map((key) => _buildSearchKeyItem(key)).toList(),
                ),
              ),
            ),
          ),
          // Control row (language, symbol toggle, space, submit)
          Expanded(child: _buildKeyboardControlRow()),
        ],
      ),
    );
  }

  /// Returns character rows based on language + symbol page.
  List<List<String>> _getSearchKeyRows() {
    if (_useGujarati) {
      switch (_symbolPage) {
        case 1: // Gujarati matras + punctuation + Gujarati numbers
          return [
            ['ાં', 'િ', 'ી', 'ુ', 'ૂ', 'ૃ', 'ે', 'ૈ', 'ો', 'ૌ'],
            ['ં', 'ઃ', '્', 'ઽ', 'ૐ', '.', ',', '!', '?', '।'],
            ['૧', '૨', '૩', '૪', '૫', '૬', '૭', '૮', '૯', '૦'],
            ['⇄', '@', '#', '₹', '(', ')', '-', '"', "'", '⌫'],
          ];
        case 2: // More symbols (numbers + math + currency)
          return [
            ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
            ['*', '+', '=', '/', '%', '&', '|', '\\', '~', '`'],
            ['<', '>', '[', ']', '{', '}', '_', ';', ':', '।'],
            ['⇄', '\$', '€', '¥', '£', '©', '®', '™', '^', '⌫'],
          ];
        default: // Gujarati ABC
          return [
            ['અ', 'આ', 'ઇ', 'ઈ', 'ઉ', 'ઊ', 'એ', 'ઐ', 'ઓ', 'ઔ'],
            ['ક', 'ખ', 'ગ', 'ઘ', 'ચ', 'છ', 'જ', 'ઝ', 'ટ', 'ઠ'],
            ['ડ', 'ઢ', 'ણ', 'ત', 'થ', 'દ', 'ધ', 'ન', 'પ', 'ફ'],
            ['બ', 'ભ', 'મ', 'ય', 'ર', 'લ', 'વ', 'શ', 'ષ', 'સ', 'હ'],
          ];
      }
    } else {
      switch (_symbolPage) {
        case 1: // English symbols page 1
          return [
            ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
            ['@', '#', '₹', '&', '_', '-', '(', ')', '/', '%'],
            ['*', '"', "'", ':', ';', '!', '?', '+', '='],
            ['⇄', ',', '.', '\\', '|', '<', '>', '{', '}', '⌫'],
          ];
        case 2: // English symbols page 2
          return [
            ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
            ['\$', '€', '¥', '£', '©', '®', '™', '~', '`', '^'],
            ['[', ']', '{', '}', '°', '¿', '¡', '¬', '√'],
            ['⇄', '×', '÷', '±', '∞', '≈', '§', '¶', '•', '⌫'],
          ];
        default: // English QWERTY
          return [
            ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
            ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
            ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'],
            ['z', 'x', 'c', 'v', 'b', 'n', 'm', '⌫'],
          ];
      }
    }
  }

  /// Renders a single key: handles ⌫ (backspace) and ⇄ (page toggle).
  Widget _buildSearchKeyItem(String key) {
    if (key == '⌫') {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1.5),
          child: Material(
            color: const Color(0xFF2C2C2E),
            borderRadius: BorderRadius.circular(5),
            child: InkWell(
              onTap: _onMiniBackspace,
              borderRadius: BorderRadius.circular(5),
              child: const Center(
                child: Icon(
                  Icons.backspace_outlined,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (key == '⇄') {
      final label = _symbolPage == 1 ? '2/2' : '1/2';
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1.5),
          child: Material(
            color: const Color(0xFF636366),
            borderRadius: BorderRadius.circular(5),
            child: InkWell(
              onTap: () =>
                  setState(() => _symbolPage = _symbolPage == 1 ? 2 : 1),
              borderRadius: BorderRadius.circular(5),
              child: Center(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    // Regular character key
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1.5),
        child: Material(
          color: const Color(0xFF4A4A4E),
          borderRadius: BorderRadius.circular(5),
          child: InkWell(
            onTap: () => _onMiniKeyTap(key),
            borderRadius: BorderRadius.circular(5),
            child: Center(
              child: Text(
                key,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: (_useGujarati && _symbolPage == 0) ? 13.0 : 14.0,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Bottom control row: language toggle, symbol toggle, comma, space, period, submit →.
  Widget _buildKeyboardControlRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
      child: Row(
        children: [
          // Language toggle (EN / ગુજ)
          SizedBox(
            width: 42,
            child: Material(
              color: _kAccent,
              borderRadius: BorderRadius.circular(5),
              child: InkWell(
                onTap: () => setState(() {
                  _useGujarati = !_useGujarati;
                  _symbolPage = 0;
                }),
                borderRadius: BorderRadius.circular(5),
                child: Center(
                  child: Text(
                    _useGujarati ? 'EN' : 'ગુજ',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          // Symbol page toggle (!#1 / ABC)
          SizedBox(
            width: 42,
            child: Material(
              color: const Color(0xFF636366),
              borderRadius: BorderRadius.circular(5),
              child: InkWell(
                onTap: () =>
                    setState(() => _symbolPage = _symbolPage == 0 ? 1 : 0),
                borderRadius: BorderRadius.circular(5),
                child: Center(
                  child: Text(
                    _symbolPage == 0 ? '!#1' : 'ABC',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          // Comma (only on ABC page)
          if (_symbolPage == 0) ...[
            SizedBox(
              width: 32,
              child: Material(
                color: const Color(0xFF636366),
                borderRadius: BorderRadius.circular(5),
                child: InkWell(
                  onTap: () => _onMiniKeyTap(','),
                  borderRadius: BorderRadius.circular(5),
                  child: const Center(
                    child: Text(
                      ',',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          // Space bar
          Expanded(
            child: Material(
              color: const Color(0xFF636366),
              borderRadius: BorderRadius.circular(5),
              child: InkWell(
                onTap: () => _onMiniKeyTap(' '),
                borderRadius: BorderRadius.circular(5),
                child: Center(
                  child: Text(
                    _useGujarati ? 'સ્પેસ' : 'space',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ),
            ),
          ),
          // Period (only on ABC page)
          if (_symbolPage == 0) ...[
            const SizedBox(width: 4),
            SizedBox(
              width: 32,
              child: Material(
                color: const Color(0xFF636366),
                borderRadius: BorderRadius.circular(5),
                child: InkWell(
                  onTap: () => _onMiniKeyTap('.'),
                  borderRadius: BorderRadius.circular(5),
                  child: const Center(
                    child: Text(
                      '.',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(width: 4),
          // Submit → button
          SizedBox(
            width: 42,
            child: Material(
              color: _searchText.isNotEmpty
                  ? _kAccent
                  : const Color(0xFF636366),
              borderRadius: BorderRadius.circular(5),
              child: InkWell(
                onTap: _submitSearch,
                borderRadius: BorderRadius.circular(5),
                child: const Center(
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGifCard(_GifItem gif) {
    return Material(
      color: _kCardBg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _insertGifUrl(
          gif.mediaUrl.isNotEmpty ? gif.mediaUrl : gif.shareUrl,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CachedNetworkImage(
            imageUrl: gif.previewUrl,
            memCacheWidth: _gifPreviewCacheWidth,
            memCacheHeight: _gifPreviewCacheHeight,
            maxWidthDiskCache: _gifPreviewCacheWidth,
            maxHeightDiskCache: _gifPreviewCacheHeight,
            fadeInDuration: Duration.zero,
            fadeOutDuration: Duration.zero,
            filterQuality: FilterQuality.low,
            fit: BoxFit.cover,
            placeholder: (context, url) => const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: _kAccent,
                ),
              ),
            ),
            errorWidget: (context, url, error) => const Center(
              child: Icon(Icons.broken_image, color: _kCardBorder, size: 28),
            ),
          ),
        ),
      ),
    );
  }
}

/// Simple model for a GIF item from Tenor API.
class _GifItem {
  final String id;
  final String previewUrl;
  final String mediaUrl;
  final String shareUrl;

  _GifItem({
    required this.id,
    required this.previewUrl,
    required this.mediaUrl,
    required this.shareUrl,
  });

  factory _GifItem.fromTenor(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final mediaFormats = json['media_formats'] as Map<String, dynamic>? ?? {};

    String preview = '';
    String media = '';
    if (mediaFormats.containsKey('tinygif')) {
      preview = mediaFormats['tinygif']?['url']?.toString() ?? '';
      media = mediaFormats['tinygif']?['url']?.toString() ?? '';
    } else if (mediaFormats.containsKey('gif')) {
      preview = mediaFormats['gif']?['url']?.toString() ?? '';
      media = mediaFormats['gif']?['url']?.toString() ?? '';
    } else if (mediaFormats.containsKey('nanogif')) {
      preview = mediaFormats['nanogif']?['url']?.toString() ?? '';
      media = mediaFormats['nanogif']?['url']?.toString() ?? '';
    }

    final shareUrl =
        json['itemurl']?.toString() ?? json['url']?.toString() ?? preview;

    return _GifItem(
      id: id,
      previewUrl: preview,
      mediaUrl: media.isNotEmpty ? media : preview,
      shareUrl: shareUrl,
    );
  }
}
