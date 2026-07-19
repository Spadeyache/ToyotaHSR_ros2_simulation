import os
from glob import glob

from setuptools import find_packages, setup

package_name = 'sanity_check'

setup(
    name=package_name,
    version='0.0.1',
    packages=find_packages(exclude=['test']),
    data_files=[
        ('share/ament_index/resource_index/packages',
            ['resource/' + package_name]),
        ('share/' + package_name, ['package.xml']),
        # launch files go in share/ or ros2 launch can't find them
        (os.path.join('share', package_name, 'launch'),
            glob(os.path.join('launch', '*.launch.py'))),
    ],
    install_requires=['setuptools'],
    zip_safe=True,
    maintainer='magic',
    maintainer_email='magic.global.n@gmail.com',
    description='talker/listener plus a gazebo clock bridge. exists to prove the plumbing works.',
    license='MIT',
    tests_require=['pytest'],
    entry_points={
        'console_scripts': [
            'talker = sanity_check.talker:main',
            'listener = sanity_check.listener:main',
        ],
    },
)
