/// Whether [text] has from [min] to [max] characters, counted like the server
/// does.
bool isLengthWithin(String text, int min, int max) {
  final length = text.runes.length;
  return length >= min && length <= max;
}
