// Gấp dấu tiếng Việt cho tìm kiếm, giữ nguyên tên hiển thị và các chữ khác.
const _vietGroups = {
  'a': 'áàảãạăắằẳẵặâấầẩẫậ',
  'e': 'éèẻẽẹêếềểễệ',
  'i': 'íìỉĩị',
  'o': 'óòỏõọôốồổỗộơớờởỡợ',
  'u': 'úùủũụưứừửữự',
  'y': 'ýỳỷỹỵ',
  'd': 'đ',
};

final _searchLetters = {
  for (final group in _vietGroups.entries)
    for (final letter in group.value.split('')) letter: group.key,
};
final _combiningMarks = RegExp(
  r'[\u0300\u0301\u0302\u0303\u0306\u0309\u031b\u0323]',
);

String catalogSearchKey(String text) => text
    .toLowerCase()
    .replaceAll(_combiningMarks, '')
    .split('')
    .map((letter) => _searchLetters[letter] ?? letter)
    .join();
