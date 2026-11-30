<?php

/**
 * Punto de entrada público cuando el docroot apunta a la carpeta del proyecto
 * y la URL pública no incluye "/public".
 *
 * Symfony calcula la ruta solicitada restando SCRIPT_NAME de REQUEST_URI.
 * Al usar este archivo en la raíz, esa resta deja "/" para la URL del sitio
 * y "/login" para la ruta de inicio de sesión.
 */
require __DIR__.'/public/index.php';
