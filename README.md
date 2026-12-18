# cherry.li
interesting, I suppose.

## Add an old client

The **Old clients** card on the homepage opens `old-clients.html`. That archive
reads the `archivedClients` array in `clients.js`. Add one object per client:

```js
{
    name: 'Client name',
    version: '1.8.9',
    category: 'Blatant',
    description: 'A short note about this release.',
    image: 'assets/content/images/client-name.png',
    downloadUrl: 'archive/clients/client-name.jar',
    instructions: 'Add the verified installation steps for this client here.'
},
```

Put the actual download in `archive/clients/` and the screenshot in
`assets/content/images/`, or use an HTTPS URL. `image`, `version`, `category`,
`description`, and `instructions` are optional. Leave out `downloadUrl` until
the file is ready; the Download button will be disabled. Without `instructions`,
the Instructions button shows a placeholder message. Categories become filter buttons
automatically, and all entries are searchable. Use files you are comfortable
distributing and verify each download before publishing it.
