// Add one object for each client you want to archive. Put downloads in
// archive/clients/ (or use a trusted HTTPS URL), then set downloadUrl below.
// Example:
// { name: 'Client name', version: '1.8.9', category: 'Blatant',
//   description: 'A short description of the release.',
//   image: 'assets/content/images/client-name.png',
//   downloadUrl: 'archive/clients/client-name.jar' },
const archivedClients = [
    {
        name: 'Sigma 5',
        image: 'assets/content/images/sigma-5-black-logo.png',
        downloadUrl: 'https://jello.cherry.cat/5',
        instructions: 'To install Sigma 5.0, simply drag and drop all the files from the ".minecraft.zip" that you downloaded into %appdata%/.minecraft and click on "replace files in destination" if Windows asks you to replace them. Make sure you drag and drop everything.',
        instructionsUrl: 'https://jello.cherry.cat/',
        instructionsLinkText: 'Thank you, Cherry, for helping ↗'
    },
    {
        name: 'Sigma 4.11',
        image: 'assets/content/images/sigma-411-black-logo.png',
        downloadUrl: 'https://jello.cherry.cat/4/',
        instructions: 'To install Sigma 4.11 / 3.9, simply extract the "Sigma" folder from the zip file into ".minecraft/versions" like you would normally do with any regular client.',
        instructionsUrl: 'https://jello.cherry.cat/',
        instructionsLinkText: 'Thank you, Cherry, for helping ↗'
    },
    {
        name: 'Zeroday',
        image: 'assets/content/images/zeroday-black-logo.png',
        downloadUrl: 'https://hovac.top/get/f/intent//product/3/ZeroDay.zip?hash=H7ql0MoOOXmYXWe6UvJ54P2ILkfQBTbOiSLxfQJx3z1nSW1UJChpg1hOMQVi39CS',
        instructions: 'Add -noverify to the JVM arguments.'
    },
    {
        name: 'Radium',
        image: 'assets/content/images/radium-black-logo.png',
        downloadUrl: 'https://wonderland.ac/content/v2/getLink?category=clients&entry=Radium&asset=Radium%20v1.4.0%20Binary&type=DOWNLOAD',
        instructions: "Password is 'wonderland.ac'."
    },
    {
        name: 'Moon X',
        image: 'assets/content/images/moon-logo.png',
        downloadUrl: 'https://wonderland.ac/content/v2/download?category=clients&entry=MoonX&asset=MoonX%20Binary',
        instructions: "Password is 'wonderland.ac'."
    },
    {
        name: 'Moon 3',
        image: 'assets/content/images/moon-logo.png',
        downloadUrl: 'https://wonderland.ac/content/v2/getLink?category=clients&entry=Moon&asset=Moon%203.0.2%20Binary&type=DOWNLOAD',
        instructions: "Password is 'wonderland.ac'."
    },
    {
        name: 'Moon 4',
        image: 'assets/content/images/moon-logo.png',
        downloadUrl: 'https://index-contents.blahaj.services/moon-launcher-win64.exe',
        instructions: 'Run the EXE.'
    },
    {
        name: 'Fan',
        image: 'assets/content/images/fan-logo.png',
        downloadUrl: 'https://hovac.top/get/f/intent//product/35/Fan.zip?hash=RFXJ9srWcGmvVKhwwqNlBg0ktuaRSnuLHtPvx4oSYJ56pQJ7G5vUwpdUmSTN7761',
        instructions: 'Simply extract the "Fan" folder from the zip file into ".minecraft/versions" like you would normally do with any regular client.'
    },
    {
        name: 'Astolfo',
        image: 'assets/content/images/astolfo-logo.png',
        downloadUrl: 'https://wonderland.ac/content/v2/getLink?category=clients&entry=Astolfo&asset=Astolfo%20Free%20Binary&type=DOWNLOAD',
        instructions: "Password: wonderland.ac\n\n1. Use Java 8 for Astolfo; do not select Java 17.\n2. Install the Temurin 8 JRE from the link below, or run: winget install EclipseAdoptium.Temurin.8.JRE\n3. Check the Java version with: java -version\n4. In your launcher, select javaw.exe from the Java 8 installation.",
        instructionsUrl: 'https://adoptium.net/temurin/releases/?package=jre&version=8',
        instructionsLinkText: 'Download Java 8 (Temurin JRE) ↗'
    },
    {
        name: 'Exhibition',
        downloadUrl: 'https://hovac.top/get/minecraft/exhibition/download?hash=4YbGgYz9Y0kxZyuRdxjczk2AVgjUZNWL6IFqxNhlGHkzaG53YLoAD6GEWBtZEbKc',
        instructions: 'Add -noverify to the JVM arguments. If any libraries are missing, use the link below.',
        instructionsUrl: 'https://github.com/cherrypluck/exhibition-libs',
        instructionsLinkText: 'Get Exhibition libraries ↗'
    },
    {
        name: 'Tenacity',
        image: 'https://hovac.top/img/clients/minecraft/tenacity-logo.svg?v=907506f9',
        downloadUrl: 'https://wonderland.ac/content/v2/getLink?category=clients&entry=Tenacity&asset=Tenacity%205.1%20Binary&type=DOWNLOAD',
        instructions: "Password is 'wonderland.ac'."
    },
];

(() => {
    const grid = document.getElementById('client-grid');
    if (!grid) return;

    const search = document.getElementById('client-search');
    const filters = document.getElementById('client-filters');
    const count = document.getElementById('client-count');
    const empty = document.getElementById('client-empty');
    const instructionsDialog = document.getElementById('client-instructions-dialog');
    const instructionsTitle = document.getElementById('client-instructions-title');
    const instructionsText = document.getElementById('client-instructions-text');
    const instructionsLink = document.getElementById('client-instructions-link');
    let activeCategory = 'All';

    function safeUrl(value) {
        if (typeof value !== 'string' || !value.trim()) return null;
        try {
            const url = new URL(value, location.href);
            if (url.protocol !== 'http:' && url.protocol !== 'https:') return null;
            return url.href;
        } catch {
            return null;
        }
    }

    function element(tag, className, text) {
        const node = document.createElement(tag);
        if (className) node.className = className;
        if (text) node.textContent = text;
        return node;
    }

    function makeCard(client) {
        const card = element('article', 'client-card');
        const clientSlug = client.name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
        card.id = clientSlug;
        if (['Sigma 5', 'Sigma 4.11', 'Zeroday', 'Radium'].includes(client.name)) {
            card.classList.add('client-card-featured');
        }
        const visual = element('div', 'client-card-visual');
        const visualThemes = {
            'Moon X': 'moon-x',
            'Moon 3': 'moon-3',
            Fan: 'fan',
            Astolfo: 'astolfo',
            Exhibition: 'exhibition',
            Tenacity: 'tenacity'
        };
        if (visualThemes[client.name]) card.classList.add(`client-card-${visualThemes[client.name]}`);
        const imageUrl = safeUrl(client.image);
        if (imageUrl) {
            const image = element('img', 'client-card-image');
            image.src = imageUrl;
            image.alt = `${client.name} screenshot`;
            image.loading = 'lazy';
            visual.append(image);
        } else {
            const isExhibition = client.name === 'Exhibition';
            if (isExhibition) visual.classList.add('client-card-exhibition-visual');
            visual.append(element('span', isExhibition ? 'client-card-exhibition' : 'client-card-monogram',
                isExhibition ? 'E' : String(client.name || '?').slice(0, 2).toUpperCase()));
        }
        card.append(visual);

        const body = element('div', 'client-card-body');
        body.append(element('h3', '', client.name || 'Untitled client'));
        const tags = element('div', 'client-card-tags');
        if (client.version) tags.append(element('span', 'client-tag', client.version));
        if (client.category) tags.append(element('span', 'client-tag client-tag-category', client.category));
        if (tags.childElementCount) body.append(tags);
        if (client.description) body.append(element('p', 'client-card-description', client.description));

        const actions = element('div', 'client-card-actions');
        const downloadUrl = safeUrl(client.downloadUrl);
        if (downloadUrl) {
            const link = element('a', 'client-action client-download', 'Download ↗');
            link.href = downloadUrl;
            link.target = '_blank';
            link.rel = 'noopener noreferrer';
            link.setAttribute('aria-label', `Download ${client.name}`);
            actions.append(link);
        } else {
            const button = element('button', 'client-action client-download', 'Download');
            button.type = 'button';
            button.disabled = true;
            button.title = 'Download coming soon';
            actions.append(button);
        }
        const instructions = element('button', 'client-action client-instructions', 'Instructions');
        instructions.type = 'button';
        instructions.addEventListener('click', () => {
            instructionsTitle.textContent = `${client.name} instructions`;
            instructionsText.textContent = client.instructions || 'Instructions for this client have not been added yet.';
            const helpUrl = safeUrl(client.instructionsUrl);
            instructionsLink.hidden = !helpUrl;
            if (helpUrl) {
                instructionsLink.href = helpUrl;
                instructionsLink.textContent = client.instructionsLinkText || 'More information ↗';
            }
            else {
                instructionsLink.removeAttribute('href');
                instructionsLink.textContent = '';
            }
            instructionsDialog.showModal();
        });
        actions.prepend(instructions);
        const configs = element('a', 'client-action client-configs', 'Configs ↗');
        configs.href = `configs.html?client=${encodeURIComponent(clientSlug)}#client-detail`;
        configs.setAttribute('aria-label', `View ${client.name} configs and scripts`);
        actions.append(configs);
        body.append(actions);
        card.append(body);
        return card;
    }

    function render() {
        const query = search.value.trim().toLowerCase();
        const matches = archivedClients.filter(client =>
            (activeCategory === 'All' || client.category === activeCategory) &&
            [client.name, client.version, client.category, client.description]
                .some(value => String(value || '').toLowerCase().includes(query))
        );
        grid.replaceChildren(...matches.map(makeCard));
        count.textContent = `${matches.length} ${matches.length === 1 ? 'client' : 'clients'}`;
        empty.hidden = matches.length > 0;
        empty.textContent = archivedClients.length === 0
            ? 'No clients archived yet. Add your first release to clients.js.'
            : 'No clients match your search.';
    }

    const categories = ['All', ...new Set(archivedClients.map(client => client.category).filter(Boolean))];
    for (const category of categories) {
        const button = element('button', 'client-filter', category);
        button.type = 'button';
        button.setAttribute('aria-pressed', String(category === activeCategory));
        button.addEventListener('click', () => {
            activeCategory = category;
            filters.querySelectorAll('button').forEach(item =>
                item.setAttribute('aria-pressed', String(item === button)));
            render();
        });
        filters.append(button);
    }
    search.addEventListener('input', render);
    render();
})();
