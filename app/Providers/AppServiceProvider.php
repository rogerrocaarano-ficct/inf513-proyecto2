<?php

namespace App\Providers;

use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Date;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\URL;
use Illuminate\Support\ServiceProvider;
use Illuminate\Validation\Rules\Password;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        $this->configureDefaults();
        $this->configureRootUrl();
        $this->configureAuthorization();
    }

    /**
     * Keep generated URLs inside the path prefix when the site is served from a subdirectory.
     */
    public function configureRootUrl(): void
    {
        $appUrl = (string) config('app.url');
        $path = parse_url($appUrl, PHP_URL_PATH);

        if (is_string($path) && $path !== '' && $path !== '/') {
            URL::useOrigin(rtrim($appUrl, '/'));
        }
    }

    /**
     * Configure default behaviors for production-ready applications.
     */
    protected function configureDefaults(): void
    {
        Date::use(CarbonImmutable::class);

        DB::prohibitDestructiveCommands(
            app()->isProduction(),
        );

        // UC-018 BR-005: A password has at least 8 characters (OQ-042).
        Password::defaults(fn (): Password => Password::min(8));
    }

    /**
     * Grant every ability named after a permission key to the users whose roles hold it (ADR-005, NFR-005).
     */
    protected function configureAuthorization(): void
    {
        Gate::before(fn (User $user, string $ability): ?bool => $user->hasPermission($ability) ? true : null);
    }
}
