<?php

test('redirects guests to the login screen', function () {
    $this->get(route('home'))
        ->assertRedirectToRoute('login');
});

test('la redirección de la raíz conserva el prefijo del subdirectorio', function () {
    $response = $this->get(route('home'));

    expect($response->headers->get('Location'))->toBe('login');
});
