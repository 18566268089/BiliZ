import org.gradle.api.artifacts.repositories.MavenArtifactRepository

// Execute the actual init script with lifecycle/repository test doubles.
class Repositories {
    List entries = []
    List observers = []
    def all(Closure callback) { observers << callback; entries.each(callback) }
    def add(String address) {
        def state = [url: URI.create(address), name: 'fixture']
        def repository = [
            getUrl: { -> state.url },
            setUrl: { Object value -> state.url = value instanceof URI ? value : URI.create(value.toString()) },
            getName: { -> state.name },
            setName: { String value -> state.name = value },
        ] as MavenArtifactRepository
        entries << repository
        observers.each { it(repository) }
        repository
    }
    def maven(Closure action) {
        def repository = add('https://initial.invalid')
        action.delegate = repository
        action.resolveStrategy = Closure.DELEGATE_FIRST
        action.call()
        observers.each { it(repository) }
        repository
    }
    def google() { add('https://dl.google.com/dl/android/maven2') }
    def gradlePluginPortal() { add('https://plugins.gradle.org/m2') }
    def call(Closure action) { action.delegate = this; action.resolveStrategy = Closure.DELEGATE_FIRST; action.call() }
}
class Lifecycle {
    List settingsActions = []
    List projectActions = []
    def beforeSettings(Closure callback) { settingsActions << callback }
    def beforeProject(Closure callback) { projectActions << callback }
}
def lifecycle = new Lifecycle()
new GroovyShell(this.class.classLoader, new Binding([gradle: lifecycle])).evaluate(new File(args[0]))
def mirror = System.getenv('BILIVIDEO_REPOSITORIES') == 'aliyun'
['app', 'flutter-included-build'].each { name ->
    def plugins = new Repositories()
    def dependencies = new Repositories()
    dependencies.add('https://repo.maven.apache.org/maven2')
    def settings = [pluginManagement: [repositories: plugins], dependencyResolutionManagement: [repositories: dependencies]]
    lifecycle.settingsActions.each { it(settings) }
    dependencies.add('https://repo1.maven.org/maven2')
    def project = [repositories: new Repositories(), buildscript: [repositories: new Repositories()]]
    lifecycle.projectActions.each { it(project) }
    project.repositories.add('https://repo.maven.apache.org/maven2')
    project.buildscript.repositories.add('https://maven.google.com')
    project.repositories.add('https://storage.googleapis.com/download.flutter.io')
    def expectedCentral = mirror ? 'maven.aliyun.com' : 'repo.maven.apache.org'
    assert dependencies.entries[0].url.host == expectedCentral
    assert project.repositories.entries[0].url.host == expectedCentral
    assert project.repositories.entries[1].url.host == 'storage.googleapis.com'
    if (mirror) {
        assert dependencies.entries[1].url.path == '/repository/central'
        assert plugins.entries*.url*.host.every { it == 'maven.aliyun.com' }
        assert project.buildscript.repositories.entries[0].url.path == '/repository/google'
    } else {
        assert plugins.entries*.url*.host.contains('plugins.gradle.org')
        assert project.buildscript.repositories.entries[0].url.host == 'maven.google.com'
    }
}
println("PASS: ${mirror ? 'mirror' : 'official'} routing covers plugin, dependency and buildscript repositories in app and included build; Flutter engine origin is preserved")
