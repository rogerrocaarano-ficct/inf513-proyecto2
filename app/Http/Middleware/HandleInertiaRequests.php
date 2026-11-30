<?php

namespace App\Http\Middleware;

use App\Models\CommitteeMember;
use App\Models\MenuItem;
use App\Models\User;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use Inertia\Middleware;

class HandleInertiaRequests extends Middleware
{
    /**
     * The root template that's loaded on the first page visit.
     *
     * @see https://inertiajs.com/server-side-setup#root-template
     *
     * @var string
     */
    protected $rootView = 'app';

    /**
     * Determines the current asset version.
     *
     * @see https://inertiajs.com/asset-versioning
     */
    public function version(Request $request): ?string
    {
        return parent::version($request);
    }

    /**
     * Define the props that are shared by default.
     *
     * @see https://inertiajs.com/shared-data
     *
     * @return array<string, mixed>
     */
    public function share(Request $request): array
    {
        $user = $request->user();

        return [
            ...parent::share($request),
            'name' => config('app.name'),
            'auth' => [
                'user' => $user,
                'permissions' => fn (): array => $user?->permissionKeys() ?? [],
            ],
            'menu' => fn (): array => $user === null ? [] : $this->menuFor($user),
            'sidebarOpen' => ! $request->hasCookie('sidebar_state') || $request->cookie('sidebar_state') === 'true',
        ];
    }

    /**
     * The menu options the permissions of all the user's roles enable, in their order.
     *
     * @return list<array{title: string, href: string, icon: string|null}>
     */
    private function menuFor(User $user): array
    {
        // UC-018 BR-006: The menu holds the options the permissions of all the user's roles enable.
        return array_values(MenuItem::query()
            ->whereNull('parent_id')
            ->whereNotNull('route_name')
            ->whereHas('permission', fn (Builder $query) => $query->whereIn('key', $user->permissionKeys()))
            ->orderBy('sort_order')
            ->get()
            ->filter(fn (MenuItem $item): bool => Route::has($item->route_name))
            // UC-005 BR-001: Only the workshop teacher, the reviewer, sees the project profiles option (OQ-056).
            ->filter(fn (MenuItem $item): bool => $item->route_name !== 'project-profiles.index'
                || $user->teacher?->is_workshop_teacher === true)
            // UC-008 BR-001, OQ-060: Only a current committee member sees the review option.
            ->filter(fn (MenuItem $item): bool => $item->route_name !== 'committee-reviews.index'
                || $this->isCurrentCommitteeMember($user))
            ->map(fn (MenuItem $item): array => [
                'title' => $item->title,
                'href' => $this->pathForRoute($item->route_name),
                'icon' => $item->icon,
            ])
            ->all());
    }

    /**
     * The path of a named route, including the subdirectory where the site is published.
     */
    private function pathForRoute(string $routeName): string
    {
        $path = parse_url(route($routeName), PHP_URL_PATH);

        return is_string($path) ? $path : '/';
    }

    /**
     * UC-008 BR-001: the permission is by role, but the option is only for a current committee member (OQ-060).
     */
    private function isCurrentCommitteeMember(User $user): bool
    {
        $teacherId = $user->teacher?->id;

        if ($teacherId === null) {
            return false;
        }

        return CommitteeMember::query()
            ->where('teacher_id', $teacherId)
            ->current()
            ->exists();
    }
}
