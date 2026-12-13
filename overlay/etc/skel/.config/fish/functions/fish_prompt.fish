function fish_prompt
    # The home folder as ~ (only a whole folder: not /home/knapsack for /home/knap)
    set -l dir (string replace -r -- '^'(string escape --style=regex -- $HOME)'(?=/|$)' '~' $PWD)
    printf '[%s]$' $dir
end
