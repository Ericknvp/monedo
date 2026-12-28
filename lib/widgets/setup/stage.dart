enum SetupStage {
  welcome('Inicio', 'Te damos la bienvenida',
      'Elige cómo organizar tu dinero en Monedo. Puedes cambiar tus preferencias más adelante.'),
  currency('Moneda', '¿Qué moneda usas?',
      'Así verás los importes de tus bolsillos, movimientos y metas.'),
  accounts('Bolsillos', '¿Dónde guardas tu dinero?',
      'Crea un bolsillo por cada lugar donde manejas dinero. Añade al menos uno para continuar.'),
  categories('Categorías', '¿En qué gastas?',
      'Elige las categorías que quieres ver al registrar movimientos. Puedes crear las tuyas.'),
  goal('Meta opcional', '¿Para qué quieres ahorrar?',
      'Puedes crear una meta ahora o dejarla para después.'),
  summary('Resumen', 'Todo a tu gusto',
      'Revisa tus elecciones. Toca un apartado para ajustarlo antes de entrar.');

  const SetupStage(this.label, this.title, this.description);
  final String label, title, description;
}
