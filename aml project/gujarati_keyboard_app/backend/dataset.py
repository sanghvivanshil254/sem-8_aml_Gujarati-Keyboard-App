"""
Gujarati Text Dataset Preparation & Cleaning
=============================================
Prepares a Gujarati text corpus for training the BiLSTM model.
Uses character-level tokenization with proper Unicode handling.
"""

import json
import re
import os
import numpy as np

# ---------------------------------------------------------------------------
# Sample Gujarati corpus  – news-style sentences covering diverse vocabulary.
# In production, replace with a large open-source Gujarati corpus
# (e.g., AI4Bharat IndicNLP, Oscar, CC-100).
# ---------------------------------------------------------------------------
GUJARATI_CORPUS = """
ગુજરાત ભારતનું એક મહત્વનું રાજ્ય છે જે પશ્ચિમ ભાગમાં આવેલું છે
ગુજરાતની રાજધાની ગાંધીનગર છે અને અમદાવાદ સૌથી મોટું શહેર છે
ગુજરાતી ભાષા ગુજરાતની મુખ્ય ભાષા છે જે કરોડો લોકો બોલે છે
મહાત્મા ગાંધી ગુજરાતના પોરબંદર શહેરમાં જન્મ્યા હતા
સરદાર વલ્લભભાઈ પટેલ ગુજરાતના મહાન નેતા હતા
ગુજરાતમાં ઘણા ઐતિહાસિક સ્થળો આવેલા છે
ગાંધીનગર ભારતની સૌથી સુંદર રાજધાની માનવામાં આવે છે
અમદાવાદ ગુજરાતનું આર્થિક કેન્દ્ર છે
સુરત ગુજરાતનું બીજું સૌથી મોટું શહેર છે
રાજકોટ ગુજરાતનું એક મહત્વનું શહેર છે
ગુજરાતમાં કપાસ અને મગફળીનું ઉત્પાદન વધારે થાય છે
ગુજરાતની આર્થિક સ્થિતિ ખૂબ મજબૂત છે
ગુજરાતમાં ઉદ્યોગો ખૂબ વિકસિત છે
ગુજરાતમાં શિક્ષણનું સ્તર ઊંચું છે
ગુજરાતના લોકો ખૂબ મહેનતુ અને ઉદ્યમી છે
ભારતીય અર્થવ્યવસ્થામાં ગુજરાતનો મોટો ફાળો છે
ગુજરાતમાં ઘણા મંદિરો અને ધાર્મિક સ્થળો આવેલા છે
સોમનાથ મંદિર ગુજરાતનું પ્રસિદ્ધ મંદિર છે
દ્વારકા ગુજરાતનું પવિત્ર તીર્થસ્થળ છે
ગિરનાર પર્વત ગુજરાતમાં આવેલો છે
ગીર રાષ્ટ્રીય ઉદ્યાન ગુજરાતમાં આવેલું છે
ગીરના જંગલમાં એશિયાટિક સિંહ જોવા મળે છે
કચ્છનું રણ ગુજરાતની વિશેષતા છે
રણોત્સવ કચ્છનો પ્રસિદ્ધ ઉત્સવ છે
નવરાત્રી ગુજરાતનો સૌથી લોકપ્રિય તહેવાર છે
ઉત્તરાયણ ગુજરાતમાં ખૂબ ઉત્સાહથી ઉજવાય છે
ગુજરાતી ખાણીપીણી ખૂબ સ્વાદિષ્ટ છે
ઢોકળા અને ખાંડવી ગુજરાતની પ્રસિદ્ધ વાનગી છે
થેપલા ગુજરાતની પરંપરાગત રોટલી છે
ગુજરાતના લોકો શાકાહારી ભોજન વધારે પસંદ કરે છે
ગુજરાતમાં વેપાર અને વાણિજ્ય ખૂબ વિકસિત છે
ગુજરાતના બંદરો ભારતના મહત્વના બંદરો છે
કંડલા બંદર ગુજરાતનું મહત્વનું બંદર છે
ગુજરાત સરકાર વિકાસ માટે ઘણા કાર્યક્રમો ચલાવે છે
ગુજરાતમાં ટેકનોલોજી ક્ષેત્રે ઘણો વિકાસ થયો છે
ગુજરાતમાં સોલાર ઊર્જા ઉત્પાદનમાં ભારતમાં અગ્રેસર છે
ગુજરાતમાં શિક્ષણ સંસ્થાઓ ઘણી સારી છે
આઈઆઈએમ અમદાવાદ ભારતની શ્રેષ્ઠ સંસ્થાઓમાંની એક છે
ગુજરાત યુનિવર્સિટી ગુજરાતની જૂનામાં જૂની યુનિવર્સિટી છે
ગુજરાતમાં ક્રિકેટ ખૂબ લોકપ્રિય રમત છે
નરેન્દ્ર મોદી સ્ટેડિયમ વિશ્વનું સૌથી મોટું ક્રિકેટ સ્ટેડિયમ છે
ગુજરાતની સંસ્કૃતિ ખૂબ સમૃદ્ધ છે
ગરબા ગુજરાતની પરંપરાગત નૃત્ય કળા છે
ગુજરાતી સાહિત્ય ખૂબ સમૃદ્ધ છે
નરસિંહ મહેતા ગુજરાતી ભાષાના આદિ કવિ છે
મહાત્મા ગાંધીએ ભારતની સ્વતંત્રતા માટે ઘણો સંઘર્ષ કર્યો
ગુજરાતમાં પ્રવાસન ઉદ્યોગ ખૂબ વિકસિત છે
ભારતનું પ્રથમ વિશ્વ ધરોહર શહેર અમદાવાદ છે
ગુજરાતમાં રોજગારીની ઘણી તકો ઉપલબ્ધ છે
ગુજરાતના યુવાનો દેશ અને વિદેશમાં નામ કમાઈ રહ્યા છે
ગુજરાતનું ભવિષ્ય ખૂબ ઉજ્જવળ છે
આ ગુજરાતી ભાષાનું ઉદાહરણ છે
આ વાક્ય ગુજરાતી ભાષામાં લખાયેલું છે
ગુજરાતી ભાષા ખૂબ સુંદર અને મધુર છે
ગુજરાતી ભાષાનો ઇતિહાસ ખૂબ જૂનો છે
ગુજરાતી લિપિ દેવનાગરી લિપિ જેવી છે
ગુજરાતીમાં ઘણા સારા પુસ્તકો લખાયેલા છે
આજે હવામાન ખૂબ સારું છે
આજે ખૂબ ગરમી છે
કાલે વરસાદ પડશે
આકાશ ખૂબ સાફ છે
પ્રકૃતિ ખૂબ સુંદર છે
ગુજરાતી ભાષા શીખવી ખૂબ સરળ છે
તમે ગુજરાતી કેમ છો
આજે બજાર ખૂબ ભરેલું છે
ગુજરાતમાં વિવિધ પ્રકારના ફળો મળે છે
ગુજરાતમાં કેરીની ઘણી જાતો મળે છે
ગુજરાતી સંગીત ખૂબ મધુર છે
ગુજરાતી ફિલ્મ ઉદ્યોગ વિકસી રહ્યો છે
ગુજરાતના લોકો ખૂબ મિલનસાર છે
ગુજરાતમાં ત્રણ ઋતુઓ આવે છે
ઉનાળો ખૂબ ગરમ હોય છે
શિયાળો ખૂબ ઠંડો હોય છે
ચોમાસામાં ખૂબ વરસાદ પડે છે
ગુજરાતી નવું વર્ષ દિવાળી પછી ઉજવાય છે
દિવાળી ગુજરાતમાં ખૂબ ધામધૂમથી ઉજવાય છે
હોળી રંગોનો તહેવાર છે
જન્માષ્ટમી ગુજરાતમાં ખૂબ ઉત્સાહથી ઉજવાય છે
ગુજરાતમાં શાંતિ અને સદ્ભાવ છે
ગુજરાતી ભાષામાં અનેક સુંદર કાવ્યો લખાયેલા છે
ગુજરાતી ભાષાનું વ્યાકરણ ખૂબ સમૃદ્ધ છે
ગુજરાતી ભાષામાં ઘણા શબ્દો સંસ્કૃતમાંથી આવ્યા છે
ગુજરાતીમાં બારાખડી ખૂબ મહત્વની છે
ગુજરાતી લેખન કળા ખૂબ પ્રાચીન છે
ગુજરાતી ભાષાનો વિકાસ સતત થઈ રહ્યો છે
ટેકનોલોજીમાં ગુજરાતી ભાષાનો ઉપયોગ વધી રહ્યો છે
ગુજરાતી ભાષામાં ઈન્ટરનેટ પર ઘણી સામગ્રી ઉપલબ્ધ છે
ગુજરાતી ભાષા ભારતની અધિકૃત ભાષાઓમાંની એક છે
ગુજરાતી ભાષા બોલનારાઓની સંખ્યા કરોડોમાં છે
વિશ્વભરમાં ગુજરાતી ભાષા બોલાય છે
અમેરિકા અને બ્રિટનમાં ઘણા ગુજરાતી લોકો વસે છે
ગુજરાતી ડાયસ્પોરા ખૂબ મોટો છે
ગુજરાતી ભાષાનું ભવિષ્ય ખૂબ ઉજ્જવળ છે
ગુજરાતી ભાષા આપણી ઓળખ છે
ગુજરાતી ભાષા આપણી સંસ્કૃતિનો ભાગ છે
ગુજરાતી ભાષાનું જતન કરવું ખૂબ જરૂરી છે
ગુજરાતી ભાષામાં લખવું અને વાંચવું ખૂબ આનંદદાયક છે
""".strip()


class GujaratiTokenizer:
    """Character-level tokenizer for Gujarati text with Unicode handling."""

    PAD_TOKEN = "<PAD>"
    UNK_TOKEN = "<UNK>"
    BOS_TOKEN = "<BOS>"
    EOS_TOKEN = "<EOS>"

    def __init__(self):
        self.char_to_idx = {}
        self.idx_to_char = {}
        self.vocab_size = 0

    def fit(self, text: str):
        """Build vocabulary from text corpus."""
        special_tokens = [self.PAD_TOKEN, self.UNK_TOKEN, self.BOS_TOKEN, self.EOS_TOKEN]
        chars = sorted(set(text))

        self.char_to_idx = {}
        for i, token in enumerate(special_tokens):
            self.char_to_idx[token] = i

        for i, ch in enumerate(chars):
            self.char_to_idx[ch] = i + len(special_tokens)

        self.idx_to_char = {v: k for k, v in self.char_to_idx.items()}
        self.vocab_size = len(self.char_to_idx)
        print(f"Vocabulary size: {self.vocab_size}")
        return self

    def encode(self, text: str) -> list:
        """Encode text to list of indices."""
        unk_idx = self.char_to_idx[self.UNK_TOKEN]
        return [self.char_to_idx.get(ch, unk_idx) for ch in text]

    def decode(self, indices: list) -> str:
        """Decode indices back to text."""
        special_idxs = {
            self.char_to_idx.get(self.PAD_TOKEN, -1),
            self.char_to_idx.get(self.BOS_TOKEN, -1),
            self.char_to_idx.get(self.EOS_TOKEN, -1),
        }
        chars = []
        for idx in indices:
            if idx in special_idxs:
                continue
            chars.append(self.idx_to_char.get(idx, ""))
        return "".join(chars)

    def save(self, path: str):
        """Save tokenizer vocabulary to JSON."""
        data = {
            "char_to_idx": self.char_to_idx,
            "idx_to_char": {str(k): v for k, v in self.idx_to_char.items()},
            "vocab_size": self.vocab_size,
        }
        os.makedirs(os.path.dirname(path) if os.path.dirname(path) else ".", exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
        print(f"Tokenizer saved to {path}")

    def load(self, path: str):
        """Load tokenizer vocabulary from JSON."""
        with open(path, "r", encoding="utf-8") as f:
            data = json.load(f)
        self.char_to_idx = data["char_to_idx"]
        self.idx_to_char = {int(k): v for k, v in data["idx_to_char"].items()}
        self.vocab_size = data["vocab_size"]
        print(f"Tokenizer loaded from {path} (vocab_size={self.vocab_size})")
        return self


def clean_gujarati_text(text: str) -> str:
    """Clean and normalize Gujarati text."""
    # Keep Gujarati Unicode range (0A80-0AFF), spaces, newlines, and common punctuation
    text = re.sub(r'[^\u0A80-\u0AFF\s।,.!?૦-૯0-9]', '', text)
    # Normalize whitespace
    text = re.sub(r'[ \t]+', ' ', text)
    # Remove empty lines
    lines = [line.strip() for line in text.split('\n') if line.strip()]
    return '\n'.join(lines)


def prepare_sequences(text: str, tokenizer: GujaratiTokenizer, seq_length: int = 40):
    """Create input-output sequence pairs for training."""
    encoded = tokenizer.encode(text)
    sequences_in = []
    sequences_out = []

    for i in range(0, len(encoded) - seq_length):
        seq_in = encoded[i:i + seq_length]
        seq_out = encoded[i + seq_length]
        sequences_in.append(seq_in)
        sequences_out.append(seq_out)

    X = np.array(sequences_in, dtype=np.int32)
    y = np.array(sequences_out, dtype=np.int32)
    print(f"Prepared {len(X)} sequences of length {seq_length}")
    return X, y


if __name__ == "__main__":
    # Demo: clean and tokenize
    cleaned = clean_gujarati_text(GUJARATI_CORPUS)
    tokenizer = GujaratiTokenizer()
    tokenizer.fit(cleaned)

    sample = "ગુજરાત ભારતનું"
    encoded = tokenizer.encode(sample)
    decoded = tokenizer.decode(encoded)
    print(f"Original : {sample}")
    print(f"Encoded  : {encoded}")
    print(f"Decoded  : {decoded}")

    X, y = prepare_sequences(cleaned, tokenizer, seq_length=40)
    print(f"X shape: {X.shape}, y shape: {y.shape}")
