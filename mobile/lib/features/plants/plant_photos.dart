class PlantPhotoData {
  const PlantPhotoData(this.url, this.attribution, this.source);
  final String url, attribution, source;
}

// Keep the same credited reference photographs used by the web catalogue.
const plantPhotos = <String, PlantPhotoData>{
  'PLANT_001': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/471053197/medium.jpg',
    '(c) Kevin Faccenda, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/262170032',
  ),
  'PLANT_002': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/718031117/medium.jpg',
    '(c) rajesh rocky, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/391842533',
  ),
  'PLANT_003': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/211398012/medium.jpg',
    '(c) Dinesh Valke, some rights reserved (CC BY-SA)',
    'https://www.inaturalist.org/observations/124704316',
  ),
  'PLANT_004': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/192134859/medium.jpg',
    '(c) Yoav Daniel Bar-Ness, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/113736804',
  ),
  'PLANT_005': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/717068425/medium.jpg',
    '(c) HM Emon, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/391343775',
  ),
  'PLANT_006': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/273104609/medium.jpg',
    '(c) Andrew Hankey, some rights reserved (CC BY-SA)',
    'https://www.inaturalist.org/observations/157993231',
  ),
  'PLANT_007': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/419955210/medium.jpeg',
    'No attribution requested (CC0)',
    'https://www.inaturalist.org/observations/236086938',
  ),
  'PLANT_008': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/141694281/medium.jpeg',
    '(c) C L Dheeraj, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/86053510',
  ),
  'PLANT_009': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/592597313/medium.jpg',
    '(c) Douglas Goldman, some rights reserved (CC BY-SA)',
    'https://www.inaturalist.org/observations/327133408',
  ),
  'PLANT_010': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/183513208/medium.jpeg',
    '(c) Meng-Chi Hung, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/108936791',
  ),
  'PLANT_011': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/55685580/medium.jpeg',
    '(c) Ong Jyh Seng, some rights reserved (CC BY-SA)',
    'https://www.inaturalist.org/observations/35321042',
  ),
  'PLANT_012': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/281809528/medium.jpeg',
    '(c) Ricard Busquets Reverte, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/162966700',
  ),
  'PLANT_013': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/121293706/medium.jpg',
    '(c) Dinesh Valke, some rights reserved (CC BY-SA)',
    'https://www.inaturalist.org/observations/74227754',
  ),
  'PLANT_014': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/729378315/medium.jpg',
    '(c) zebedeugalinha, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/397656267',
  ),
  'PLANT_015': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/9199195/medium.jpeg',
    '(c) Jose Luis Leon de la Luz, some rights reserved (CC BY)',
    'http://conabio.inaturalist.org/observations/7144825',
  ),
  'PLANT_016': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/538512426/medium.jpg',
    '(c) mikazilla, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/298931869',
  ),
  'PLANT_017': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/747732414/medium.jpg',
    '(c) Dinesh Valke, some rights reserved (CC BY-SA)',
    'https://www.inaturalist.org/observations/406935542',
  ),
  'PLANT_018': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/606492550/medium.jpg',
    '(c) Marcio Santos Ferreira, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/334023025',
  ),
  'PLANT_019': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/437364703/medium.jpeg',
    'No attribution requested (CC0)',
    'https://www.inaturalist.org/observations/245131729',
  ),
  'PLANT_020': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/460777736/medium.jpg',
    'No attribution requested (CC0)',
    'https://www.inaturalist.org/observations/256929691',
  ),
  'PLANT_021': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/202250259/medium.jpg',
    '(c) Agnes, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/119630644',
  ),
  'PLANT_022': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/30269758/medium.jpeg',
    '(c) Jagdish Supekar, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/19655004',
  ),
  'PLANT_023': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/4568925/medium.jpg',
    '(c) Andreas Rockstein, some rights reserved (CC BY-SA)',
    'http://www.inaturalist.org/observations/3890960',
  ),
  'PLANT_024': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/44451285/medium.jpg',
    'No attribution requested (CC0)',
    'https://www.inaturalist.org/observations/28511906',
  ),
  'PLANT_025': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/675043766/medium.jpg',
    'No attribution requested (CC0)',
    'https://www.inaturalist.org/observations/369551525',
  ),
  'PLANT_026': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/123786286/medium.jpeg',
    'No attribution requested (CC0)',
    'https://www.inaturalist.org/observations/75646196',
  ),
  'PLANT_027': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/105341351/medium.jpeg',
    'No attribution requested (CC0)',
    'https://www.inaturalist.org/observations/65446730',
  ),
  'PLANT_028': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/378420236/medium.jpeg',
    '(c) Brandon Corder, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/214111872',
  ),
  'PLANT_029': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/454182515/medium.jpeg',
    '(c) Stephanie Tran, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/253633321',
  ),
  'PLANT_030': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/246755925/medium.jpg',
    '(c) Proteros, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/143838780',
  ),
  'PLANT_031': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/276234994/medium.jpg',
    '(c) P Jeganathan, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/159869497',
  ),
  'PLANT_032': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/1844987/medium.jpg',
    'No attribution requested (CC0)',
    'https://www.inaturalist.org/observations/1488390',
  ),
  'PLANT_033': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/103330983/medium.jpg',
    '(c) Swarochi Tathagath, some rights reserved (CC BY)',
    'https://www.inaturalist.org/observations/64287124',
  ),
  'PLANT_034': PlantPhotoData(
    'https://inaturalist-open-data.s3.amazonaws.com/photos/289239525/medium.jpg',
    '(c) Douglas Goldman, some rights reserved (CC BY-SA)',
    'https://www.inaturalist.org/observations/166995659',
  ),
};
