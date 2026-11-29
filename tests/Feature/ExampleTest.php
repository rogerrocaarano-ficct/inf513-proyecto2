<?php

test('redirects guests to the login screen', function () {
    $this->get(route('home'))
        ->assertRedirectToRoute('login');
});
