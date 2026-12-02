function dot --wraps git -d "git for the dotfiles repo (~/.cfg, work tree ~)"
    command git --git-dir=$HOME/.cfg --work-tree=$HOME $argv
end
