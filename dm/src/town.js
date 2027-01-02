// Demo content. These names and rewards are configurable scenario values.
export const town = {
  locations: [
    { id: 'shop', name: '商店', description: '柜台摆着旅行用品。' },
    { id: 'guild', name: '冒险者协会', description: '联络员维斯佩尔守着委托台。' },
    { id: 'ruins', name: '遗迹入口', description: '石门旁有一块刻着符文的石碑。' },
  ],
  npc: { name: '维斯佩尔', location: 'guild', dialogue: '遗迹入口的石碑似乎有异常。你愿意去调查吗？' },
  quest: { name: '调查石碑', reward: 50 },
  target: '石碑',
};

export function findLocation(name) {
  return town.locations.find(location => location.id === name || location.name === name);
}
