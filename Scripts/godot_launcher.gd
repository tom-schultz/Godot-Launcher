extends Control

const PROJECT_DIR_KEY : String = "project_dir"
const INSTALL_DIR_KEY : String = "install_dir"

var _install_dir : String = "installs"
var _install_scene : PackedScene = preload("res://Scenes/install.tscn")
var _project_dir : String = "projects"
var _project_scene : PackedScene = preload("res://Scenes/project.tscn")

# Called when the node enters the scene tree for the first time.
func _ready():
	_initialize_paths()
	_initialize_controls()
	_build_project_controls()
	_build_install_controls()
	
#	var window = get_window()
#	var size = DisplayServer.screen_get_size()
#	window.size = 0.75 * size
#	window.position = size * 0.125
	

func _build_lock(lock_path : String, project_dir: String, maj_minor : String):
	var csharp = false
	
	for file in DirAccess.get_files_at(project_dir):
		if file.ends_with(".sln"):
			csharp = true
			break
	
	var installs = DirAccess.get_directories_at(_install_dir)
	# We assume that engine versions are named such that they sort by version number
	installs.sort()
	# We want the latest version first and assume that this will get it for us
	installs.reverse()

	for install in installs:
		if not install.begins_with("Godot_v"):
			continue

		if install.contains(maj_minor) and (not csharp or install.contains("mono")):
			var agnostic_install : String = _get_platform_agnostic_install(install)
			print("Locking %s at version %s." % [project_dir, agnostic_install])
			var file = FileAccess.open(lock_path, FileAccess.WRITE)
			file.store_string(agnostic_install)
			file.close()
			return install

	return null

func _build_install_controls():
	for install in DirAccess.get_directories_at(_install_dir):
		if not install.begins_with("Godot"):
			continue
			
		var install_path : String = "%s/%s/%s" % [_install_dir, install, install]
		
		if OS.has_feature("windows") and not install_path.ends_with(".exe"):
			install_path += ".exe"
		
		var new_install = _install_scene.instantiate()
		%InstallsContainer.add_child(new_install)
		new_install.setup(install, install_path)

func _build_project_controls():
	var projects : Array[ProjectButton] = []
	
	for project in DirAccess.get_directories_at(_project_dir):
		var project_path : String = "%s/%s" % [_project_dir, project]
		var project_file_path : String = project_path + "/project.godot"
		var lock_path : String = project_path + "/godot-version.lock"
		var godot_version = null
		var maj_minor = _get_maj_minor(project_file_path)
		var last_modified : int = 0
		
		if maj_minor == null:
			continue
		
		if not FileAccess.file_exists(project_file_path):
			continue

		if FileAccess.file_exists(lock_path):
			var platform_agnostic_install : String = FileAccess.get_file_as_string(lock_path)
			godot_version = FileAccess.get_file_as_string(lock_path)
			last_modified = FileAccess.get_modified_time(project_file_path)
		else:
			godot_version = _build_lock(lock_path, project_path, maj_minor)
		
		var new_project = _project_scene.instantiate() as ProjectButton
		new_project.set_last_modified(last_modified)
		projects.append(new_project)
		var executable_filename : String = godot_version
		
		if OS.has_feature("windows"):
			godot_version += "_win64"
			executable_filename = godot_version.trim_suffix(".exe") + "_win64.exe"
		else:
			godot_version += "_linux.x86_64"
			executable_filename = godot_version.trim_suffix(".x86_64") + ".x86_64"
		
		new_project.setup(project, godot_version, "%s/%s/%s" % [_install_dir, godot_version, executable_filename], project_path)
	
	projects.sort_custom(func (a : ProjectButton, b : ProjectButton): return a.get_last_modified() > b.get_last_modified())
	
	for project in projects:
		%ProjectsContainer.add_child(project)

func _get_platform_agnostic_install(install_filename : String) -> String:
	return install_filename \
	.replace("_linux.x86_64", "") \
	.replace("_win64.exe", "")

func _get_maj_minor(project_file_path):
	var config_file = ConfigFile.new()

	if OK != config_file.load(project_file_path):
		print("Woops, couldn't find project file!")
		return null

	var features = config_file.get_value("application", "config/features")
	var maj_minor_ver = null

	if features == null:
		return null
	
	# Brittle, we'll fix this when it breaks
	# Ideally I submit a PR to Godot creating a less brittle configuration
	# than an unrelated array of "features"
	for feature in features:
		if feature.begins_with("4.") or feature.begins_with("3."):
			maj_minor_ver = feature
			break
	
	return maj_minor_ver

func _initialize_controls():
	%InstallDirLabel.text = _install_dir
	%InstallDirButton.pressed.connect(_open_install_dir)
	%InstallDirectoryDialog.dir_selected.connect(_on_install_dir_selected)
	
	%ProjectDirLabel.text = _project_dir
	%ProjectDirButton.pressed.connect(_open_project_dir)
	%ProjectDirectoryDialog.dir_selected.connect(_on_project_dir_selected)
	
func _initialize_paths():
	var exe_path : String = OS.get_executable_path()
	var exe_dir : String = exe_path.left(exe_path.rfind("/") + 1)
	
	if LocalDB.has_key(INSTALL_DIR_KEY):
		_install_dir = LocalDB.read_key(INSTALL_DIR_KEY)
	else:
		_install_dir = exe_dir + _install_dir
	
	if LocalDB.has_key(PROJECT_DIR_KEY):
		_project_dir = LocalDB.read_key(PROJECT_DIR_KEY)
	else:
		_project_dir = exe_dir + _project_dir

func _on_install_dir_selected(dir):
	%InstallDirLabel.text = dir
	_project_dir = dir
	LocalDB.write_key(INSTALL_DIR_KEY, dir)

func _on_project_dir_selected(dir):
	%ProjectDirLabel.text = dir
	_project_dir = dir
	LocalDB.write_key(PROJECT_DIR_KEY, dir)

func _open_install_dir():
	%InstallDirectoryDialog.current_dir = _install_dir
	%InstallDirectoryDialog.popup_centered_ratio()

func _open_project_dir():
	%ProjectDirectoryDialog.current_dir = _project_dir
	%ProjectDirectoryDialog.popup_centered_ratio()
