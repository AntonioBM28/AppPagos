/// Entidad federativa de nacimiento con su clave de 2 letras de la CURP (posiciones 12 y 13).
/// Solo se usa para calcular la CURP: no se envia al servidor porque ya va dentro de ella.
enum EntidadNacimiento {
  aguascalientes('AS', 'Aguascalientes'),
  bajaCalifornia('BC', 'Baja California'),
  bajaCaliforniaSur('BS', 'Baja California Sur'),
  campeche('CC', 'Campeche'),
  chiapas('CS', 'Chiapas'),
  chihuahua('CH', 'Chihuahua'),
  ciudadDeMexico('DF', 'Ciudad de México'),
  coahuila('CL', 'Coahuila'),
  colima('CM', 'Colima'),
  durango('DG', 'Durango'),
  estadoDeMexico('MC', 'Estado de México'),
  guanajuato('GT', 'Guanajuato'),
  guerrero('GR', 'Guerrero'),
  hidalgo('HG', 'Hidalgo'),
  jalisco('JC', 'Jalisco'),
  michoacan('MN', 'Michoacán'),
  morelos('MS', 'Morelos'),
  nayarit('NT', 'Nayarit'),
  nuevoLeon('NL', 'Nuevo León'),
  oaxaca('OC', 'Oaxaca'),
  puebla('PL', 'Puebla'),
  queretaro('QT', 'Querétaro'),
  quintanaRoo('QR', 'Quintana Roo'),
  sanLuisPotosi('SP', 'San Luis Potosí'),
  sinaloa('SL', 'Sinaloa'),
  sonora('SR', 'Sonora'),
  tabasco('TC', 'Tabasco'),
  tamaulipas('TS', 'Tamaulipas'),
  tlaxcala('TL', 'Tlaxcala'),
  veracruz('VZ', 'Veracruz'),
  yucatan('YN', 'Yucatán'),
  zacatecas('ZS', 'Zacatecas'),
  extranjero('NE', 'Nací en el extranjero');

  const EntidadNacimiento(this.codigo, this.etiqueta);

  final String codigo;
  final String etiqueta;

  static EntidadNacimiento? deCodigo(String? codigo) =>
      EntidadNacimiento.values.where((e) => e.codigo == codigo).firstOrNull;
}
