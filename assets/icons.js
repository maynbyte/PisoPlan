const paths={
home:'M3 10 12 3 21 10V20H15V14H9V20H3Z',
pie:'M10 3A9 9 0 1 0 21 14H10Z M14 2V10H22A9 9 0 0 0 14 2Z',
list:'M8 6H21M8 12H21M8 18H21M3 6H3.5M3 12H3.5M3 18H3.5',
more:'M5 11a1 1 0 1 1 0 2a1 1 0 1 1 0-2M12 11a1 1 0 1 1 0 2a1 1 0 1 1 0-2M19 11a1 1 0 1 1 0 2a1 1 0 1 1 0-2',
bell:'M5 10A7 7 0 0 1 19 10V13L21 17H3L5 13Z M10 20Q12 23 14 20',
plus:'M5 12H19M12 5V19',x:'M6 6L18 18M18 6L6 18',right:'M9 6L15 12 9 18',left:'M15 6L9 12 15 18',
date:'M5 5H19Q21 5 21 7V19Q21 21 19 21H5Q3 21 3 19V7Q3 5 5 5ZM8 3V7M16 3V7M3 10H21',
cart:'M2 4H5L8 16H19L22 8H6M9 20a1 1 0 1 1 0 .1M18 20a1 1 0 1 1 0 .1',
bolt:'M14 2L4 14H11L10 22 20 9H13Z',
food:'M4 3V9Q7 13 10 9V3M7 3V21M19 21V3Q14 6 15 13H19',
car:'M3 17V11L6 5H18L21 11V17H3M3 11H21M6 17V20M18 17V20M7 14H8M16 14H17',
bag:'M4 8H20L21 21H3ZM8 10V6A4 4 0 0 1 16 6V10',
heart:'M12 21L4 13C-3 5 7 -1 12 6C17 -1 27 5 20 13Z',
tag:'M3 3H12L22 13 13 22 3 12ZM8 8H8.2',
wallet:'M3 8Q3 6 5 6H19Q21 6 21 8V19H5Q3 19 3 17ZM4 6L16 2V6M21 11H16A2 2 0 0 0 16 15H21',
down:'M12 3V16M7 11L12 16 17 11M4 16V21H20V16',
up:'M12 16V3M7 8L12 3 17 8M4 16V21H20V16',
clock:'M12 2A10 10 0 1 0 12 22A10 10 0 1 0 12 2M12 6V12L16 15',
lock:'M5 10H19V21H5ZM8 10V7A4 4 0 1 1 16 7V10M12 14V17',
check:'M4 12L10 18 20 6',search:'M10 3A7 7 0 1 1 10 17A7 7 0 1 1 10 3M15 15L21 21'
};
function icon(k,size=22){return '<svg aria-hidden="true" width="'+size+'" height="'+size+'" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" stroke-linecap="round"><path d="'+paths[k]+'"/></svg>'}
const logo='<svg aria-hidden="true" viewBox="0 0 40 40" width="36" height="36"><rect width="40" height="40" rx="12" fill="#5749dc"/><path d="M8 15L26 8V21H8" fill="#90f1c6"/><rect x="8" y="13" width="24" height="17" rx="4" fill="white"/><path d="M33 18H25a3.5 3.5 0 0 0 0 7H33" fill="#5749dc"/><circle cx="25.5" cy="21.5" r="1.5" fill="#90f1c6"/></svg>';
const walletArt='<svg aria-hidden="true" viewBox="0 0 130 110" width="110" height="100"><g transform="rotate(9 65 55)"><path d="M19 47Q19 39 27 37L94 19Q101 18 101 25V60H19" fill="#2d258f"/><g transform="rotate(-19 69 42)"><rect x="30" y="21" width="72" height="43" rx="5" fill="#96f3ce"/><rect x="36" y="27" width="60" height="31" rx="4" fill="none" stroke="#4bbc97" stroke-width="2"/><circle cx="65" cy="42" r="11" fill="#4bbc97"/></g><rect x="19" y="40" width="91" height="55" rx="11" fill="#e9e7ff"/><path d="M28 49H98" stroke="#bbb7f5" stroke-width="2" stroke-dasharray="4 4"/><rect x="80" y="56" width="34" height="23" rx="9" fill="#aaa4ff"/><circle cx="91" cy="67" r="4" fill="white"/></g><path d="M17 9L20 17 28 20 20 23 17 31 14 23 6 20 14 17Z M113 6L115 12 121 14 115 16 113 22 111 16 105 14 111 12Z" fill="#ffdb80"/></svg>';
