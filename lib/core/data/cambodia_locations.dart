class LocationOption {
  final String id;
  final String en;
  final String km;
  const LocationOption({required this.id, required this.en, required this.km});
}

const List<LocationOption> cambodiaProvinces = [
  LocationOption(id: 'Phnom Penh', en: 'Phnom Penh', km: 'រាជធានីភ្នំពេញ'),
  LocationOption(id: 'Siem Reap', en: 'Siem Reap', km: 'ខេត្តសៀមរាប'),
  LocationOption(id: 'Battambang', en: 'Battambang', km: 'ខេត្តបាត់ដំបង'),
  LocationOption(id: 'Kandal', en: 'Kandal', km: 'ខេត្តកណ្តាល'),
  LocationOption(id: 'Sihanoukville', en: 'Sihanoukville', km: 'ខេត្តព្រះសីហនុ'),
  LocationOption(id: 'Kampong Cham', en: 'Kampong Cham', km: 'ខេត្តកំពង់ចាម'),
  LocationOption(id: 'Kampot', en: 'Kampot', km: 'ខេត្តកំពត'),
  LocationOption(id: 'Takeo', en: 'Takeo', km: 'ខេត្តតាកែវ'),
  LocationOption(id: 'Kampong Chhnang', en: 'Kampong Chhnang', km: 'ខេត្តកំពង់ឆ្នាំង'),
  LocationOption(id: 'Pursat', en: 'Pursat', km: 'ខេត្តពោធិ៍សាត់'),
  LocationOption(id: 'Banteay Meanchey', en: 'Banteay Meanchey', km: 'ខេត្តបន្ទាយមានជ័យ'),
  LocationOption(id: 'Svay Rieng', en: 'Svay Rieng', km: 'ខេត្តស្វាយរៀង'),
  LocationOption(id: 'Prey Veng', en: 'Prey Veng', km: 'ខេត្តព្រៃវែង'),
  LocationOption(id: 'Kampong Speu', en: 'Kampong Speu', km: 'ខេត្តកំពង់ស្ពឺ'),
  LocationOption(id: 'Kampong Thom', en: 'Kampong Thom', km: 'ខេត្តកំពង់ធំ'),
  LocationOption(id: 'Koh Kong', en: 'Koh Kong', km: 'ខេត្តកោះកុង'),
  LocationOption(id: 'Kep', en: 'Kep', km: 'ខេត្តកែប'),
  LocationOption(id: 'Pailin', en: 'Pailin', km: 'ខេត្តប៉ៃលិន'),
  LocationOption(id: 'Preah Vihear', en: 'Preah Vihear', km: 'ខេត្តព្រះវិហារ'),
  LocationOption(id: 'Ratanakiri', en: 'Ratanakiri', km: 'ខេត្តរតនគិរី'),
  LocationOption(id: 'Mondulkiri', en: 'Mondulkiri', km: 'ខេត្តមណ្ឌលគិរី'),
  LocationOption(id: 'Stung Treng', en: 'Stung Treng', km: 'ខេត្តស្ទឹងត្រែង'),
  LocationOption(id: 'Kratie', en: 'Kratie', km: 'ខេត្តក្រចេះ'),
  LocationOption(id: 'Oddar Meanchey', en: 'Oddar Meanchey', km: 'ខេត្តឧត្តរមានជ័យ'),
  LocationOption(id: 'Tboung Khmum', en: 'Tboung Khmum', km: 'ខេត្តត្បូងឃ្មុំ'),
];

const Map<String, List<LocationOption>> cambodiaDistricts = {
  'Phnom Penh': [
    LocationOption(id: 'Tuol Kouk', en: 'Tuol Kouk', km: 'ខណ្ឌទួលគោក'),
    LocationOption(id: 'Daun Penh', en: 'Daun Penh', km: 'ខណ្ឌដូនពេញ'),
    LocationOption(id: 'Chamkar Mon', en: 'Chamkar Mon', km: 'ខណ្ឌចំការមន'),
    LocationOption(id: 'Prampir Meakkakra', en: 'Prampir Meakkakra', km: 'ខណ្ឌ៧មករា'),
    LocationOption(id: 'Boeng Keng Kang', en: 'Boeng Keng Kang', km: 'ខណ្ឌបឹងកេងកង'),
    LocationOption(id: 'Sen Sok', en: 'Sen Sok', km: 'ខណ្ឌសែនសុខ'),
    LocationOption(id: 'Mean Chey', en: 'Mean Chey', km: 'ខណ្ឌមានជ័យ'),
    LocationOption(id: 'Russei Keo', en: 'Russei Keo', km: 'ខណ្ឌឫស្សីកែវ'),
    LocationOption(id: 'Dangkao', en: 'Dangkao', km: 'ខណ្ឌដង្កោ'),
    LocationOption(id: 'Pou Senchey', en: 'Pou Senchey', km: 'ខណ្ឌពោធិ៍សែនជ័យ'),
    LocationOption(id: 'Chroy Changvar', en: 'Chroy Changvar', km: 'ខណ្ឌជ្រោយចង្វារ'),
    LocationOption(id: 'Chbar Ampov', en: 'Chbar Ampov', km: 'ខណ្ឌច្បារអំពៅ'),
    LocationOption(id: 'Prek Pnov', en: 'Prek Pnov', km: 'ខណ្ឌព្រែកព្នៅ'),
    LocationOption(id: 'Kamboul', en: 'Kamboul', km: 'ខណ្ឌកំបូល'),
  ],
  'Siem Reap': [
    LocationOption(id: 'Siem Reap Municipality', en: 'Siem Reap Municipality', km: 'ក្រុងសៀមរាប'),
    LocationOption(id: 'Prasat Bakong', en: 'Prasat Bakong', km: 'ស្រុកប្រាសាទបាគង'),
    LocationOption(id: 'Puok', en: 'Puok', km: 'ស្រុកពួក'),
    LocationOption(id: 'Banteay Srei', en: 'Banteay Srei', km: 'ស្រុកបន្ទាយស្រី'),
  ],
  'Battambang': [
    LocationOption(id: 'Battambang Municipality', en: 'Battambang Municipality', km: 'ក្រុងបាត់ដំបង'),
    LocationOption(id: 'Sangkae', en: 'Sangkae', km: 'ស្រុកសង្កែ'),
    LocationOption(id: 'Thma Koul', en: 'Thma Koul', km: 'ស្រុកថ្មគោល'),
  ],
  'Kandal': [
    LocationOption(id: 'Ta Khmau Municipality', en: 'Ta Khmau Municipality', km: 'ក្រុងតាខ្មៅ'),
    LocationOption(id: 'Kien Svay', en: 'Kien Svay', km: 'ស្រុកកៀនស្វាយ'),
    LocationOption(id: 'Angk Snuol', en: 'Angk Snuol', km: 'ស្រុកអង្គស្នួល'),
  ],
  'Sihanoukville': [
    LocationOption(id: 'Preah Sihanouk Municipality', en: 'Preah Sihanouk Municipality', km: 'ក្រុងព្រះសីហនុ'),
    LocationOption(id: 'Prey Nob', en: 'Prey Nob', km: 'ស្រុកព្រៃនប់'),
  ],
};
