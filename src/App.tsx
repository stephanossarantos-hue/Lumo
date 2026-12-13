
import { useState } from 'react';

type Tab = 'home' | 'discover' | 'create' | 'profile';

function App() {
  const [tab, setTab] = useState<Tab>('home');
  const [following, setFollowing] = useState(false);
  const [search, setSearch] = useState('');

  const navigation: { id: Tab; icon: string; label: string }[] = [
    { id: 'home', icon: '⌂', label: 'Home' },
    { id: 'discover', icon: '⌕', label: 'Discover' },
    { id: 'create', icon: '+', label: 'Create' },
    { id: 'profile', icon: '●', label: 'Profile' },
  ];

  return (
    <div className="min-h-screen bg-[#0B0A10] pb-24 text-[#F4F2FA]">
      <header className="sticky top-0 z-20 flex items-center justify-between border-b border-[#302B3C] bg-[#0B0A10]/95 p-4 backdrop-blur">
        <h1 className="text-3xl font-extrabold text-[#FFB62E]">
          Lumo
        </h1>

        <button
          type="button"
          aria-label="Notifications"
          className="rounded-full bg-[#211D2C] p-3"
          onClick={() => alert('Notifications coming soon!')}
        >
          ♡
        </button>
      </header>

      <main className="mx-auto max-w-xl p-4">
        {tab === 'home' && (
          <section>
            <h2 className="mb-4 text-2xl font-bold">For You</h2>

            <div className="flex min-h-[65vh] flex-col items-center justify-center rounded-2xl bg-[#211D2C]">
              <span className="text-5xl text-[#FFB62E]">▶</span>

              <h3 className="mt-4 text-xl font-bold">
                Your video feed
              </h3>

              <p className="mt-2 text-sm text-gray-400">
                Videos will appear here.
              </p>

              <p className="mt-1 text-xs text-gray-500">
                Be the first to share something!
              </p>
            </div>
          </section>
        )}

        {tab === 'discover' && (
          <section>
            <h2 className="mb-4 text-2xl font-bold">Discover</h2>

            <input
              value={search}
              onChange={(event) => setSearch(event.target.value)}
              placeholder="Search creators and videos..."
              className="w-full rounded-xl bg-[#211D2C] p-4 text-white outline-none focus:ring-2 focus:ring-[#FFB62E]"
            />

            <div className="mt-6 text-center text-gray-400">
              {search
                ? `Searching for "${search}"...`
                : 'Discover something new on Lumo.'}
            </div>
          </section>
        )}

        {tab === 'create' && (
          <section className="flex min-h-[60vh] flex-col items-center justify-center">
            <span className="text-6xl text-[#FFB62E]">＋</span>

            <h2 className="mt-4 text-2xl font-bold">
              Create a video
            </h2>

            <p className="mt-2 text-center text-gray-400">
              Video uploading will be available when connected to Supabase.
            </p>
          </section>
        )}

        {tab === 'profile' && (
          <section>
            <div className="flex flex-col items-center py-6">
              <div className="flex h-24 w-24 items-center justify-center rounded-full border-4 border-[#FFB62E] bg-[#30283E] text-5xl">
                👤
              </div>

              <h2 className="mt-4 text-2xl font-bold">
                Your Name
              </h2>

              <p className="text-gray-400">@yourusername</p>

              <p className="mt-2 text-sm">
                Creating little moments on Lumo.
              </p>

              <div className="mt-6 flex w-full justify-around text-center">
                <div>
                  <h3 className="text-xl font-bold">0</h3>
                  <p className="text-sm text-gray-400">Posts</p>
                </div>

                <div>
                  <h3 className="text-xl font-bold">0</h3>
                  <p className="text-sm text-gray-400">Followers</p>
                </div>

                <div>
                  <h3 className="text-xl font-bold">0</h3>
                  <p className="text-sm text-gray-400">Following</p>
                </div>
              </div>

              <div className="mt-6 flex w-full gap-3">
                <button
                  type="button"
                  onClick={() => setFollowing(!following)}
                  className="flex-1 rounded-full bg-[#FFB62E] py-3 font-bold text-black"
                >
                  {following ? 'Following' : 'Follow'}
                </button>

                <button
                  type="button"
                  onClick={() => {
                    if (navigator.share) {
                      navigator.share({
                        title: 'Lumo',
                        url: window.location.href,
                      }).catch(() => {});
                    } else {
                      alert('Copy the Lumo profile link from your browser.');
                    }
                  }}
                  className="flex-1 rounded-full border border-gray-600 py-3"
                >
                  Share Profile
                </button>
              </div>
            </div>

            <div className="grid grid-cols-3 gap-1">
              {Array.from({ length: 9 }, (_, index) => (
                <div
                  key={index}
                  className="flex aspect-square items-center justify-center rounded-lg bg-[#211D2C]"
                >
                  <span className="text-3xl text-[#FFB62E]">▶</span>
                </div>
              ))}
            </div>
          </section>
        )}
      </main>

      <nav className="fixed bottom-0 left-0 right-0 z-30 flex justify-around border-t border-[#302B3C] bg-[#15121D] px-2 pb-[max(1rem,env(safe-area-inset-bottom))] pt-3">
        {navigation.map(({ id, icon, label }) => (
          <button
            key={id}
            type="button"
            onClick={() => setTab(id)}
            aria-current={tab === id ? 'page' : undefined}
            className={`flex min-w-0 flex-col items-center gap-1 px-3 text-sm ${
              tab === id ? 'text-[#FFB62E]' : 'text-gray-400'
            }`}
          >
            <span className="text-2xl">{icon}</span>
            {label}
          </button>
        ))}
      </nav>
    </div>
  );
}

export default App;
