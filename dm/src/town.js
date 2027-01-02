// Demo content. These names and rewards are configurable scenario values.
export const town = {
  locations: [
    { id: 'shop', name: '商店', description: '商店是一间临街的木石小屋。窗边的货架摆着旅行用品，柜台后有人整理货物，店里暂时不拥挤。' },
    { id: 'guild', name: '冒险者协会', description: '协会的石砌门厅宽敞明亮，墙上挂着公告板。几名冒险者在大厅里交谈，柜台后的联络员维斯佩尔正整理委托。' },
    { id: 'ruins', name: '遗迹入口', description: '一座风化的石门立在杂草间，门边的石碑刻着浅浅的符文。这里人迹稀少，四周很安静。' },
  ],
  npc: { name: '维斯佩尔', location: 'guild', dialogue: '你可以先查看协会的委托公告。' },
  quest: { name: '调查石碑', reward: 50 },
  target: '石碑',
};

export function findLocation(name) {
  return town.locations.find(location => location.id === name || location.name === name);
}
